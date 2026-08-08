// shared-wallet-limits-routes.js

function setupSharedWalletLimitRoutes(app, pool) {

  // ── Ensure table exists ────────────────────────────────────────────────────
  async function ensureSharedWalletLimitsTable() {
    await pool.execute(`
      CREATE TABLE IF NOT EXISTS shared_wallet_limits (
        id                  INT AUTO_INCREMENT PRIMARY KEY,
        wallet_id           VARCHAR(100) NOT NULL,
        currency_code       VARCHAR(10)  NOT NULL,
        per_payment_limit   DECIMAL(15,2) NOT NULL DEFAULT 500.00,
        daily_payment_limit DECIMAL(15,2) NOT NULL DEFAULT 2000.00,
        created_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        UNIQUE KEY uq_wallet_currency (wallet_id, currency_code)
      )
    `);
  }
  ensureSharedWalletLimitsTable().catch(e =>
    console.error('⚠️  shared_wallet_limits table init error:', e.message)
  );

  // ── Default limits per currency ────────────────────────────────────────────
  function getDefaultLimits(currency) {
    switch (currency.toUpperCase()) {
      case 'MYR': return { per_payment: 500, daily_payment: 1000 };
      case 'USD':
      case 'GBP': return { per_payment: 200, daily_payment: 1000 };
      case 'SGD': return { per_payment: 200, daily_payment: 1000 };
      case 'AUD':
      case 'CAD': return { per_payment: 500, daily_payment: 1000 };
      case 'HKD': return { per_payment: 1000, daily_payment: 2000 };
      case 'JPY': return { per_payment: 20000, daily_payment: 50000 };
      case 'THB': return { per_payment: 4000, daily_payment: 10000 };
      default: return { per_payment: 250, daily_payment: 1000 };
    }
  }

  // ── GET /api/shared-wallets/:walletId/limits ───────────────────────────────
  app.get('/api/shared-wallets/:walletId/limits', async (req, res) => {
    try {
      const { walletId } = req.params;

      // ✅ Use wallet_id (not id)
      const [wallets] = await pool.execute(
        'SELECT currency_code, status FROM shared_wallets WHERE wallet_id = ?',
        [walletId]
      );
      if (wallets.length === 0) {
        return res.status(404).json({ error: 'Wallet not found' });
      }

      const currency = wallets[0].currency_code;
      const defaults = getDefaultLimits(currency);

      // Get or create limits row
      let [limits] = await pool.execute(
        'SELECT * FROM shared_wallet_limits WHERE wallet_id = ? AND currency_code = ?',
        [walletId, currency]
      );

      if (limits.length === 0) {
        await pool.execute(
          `INSERT INTO shared_wallet_limits (wallet_id, currency_code, per_payment_limit, daily_payment_limit)
           VALUES (?, ?, ?, ?)`,
          [walletId, currency, defaults.per_payment, defaults.daily_payment]
        );
        [limits] = await pool.execute(
          'SELECT * FROM shared_wallet_limits WHERE wallet_id = ? AND currency_code = ?',
          [walletId, currency]
        );
      }

      const limit = limits[0];

      // Today's total payments from this wallet
      const [usage] = await pool.execute(`
        SELECT COALESCE(SUM(amount), 0) AS total
        FROM shared_wallet_transactions
        WHERE wallet_id = ?
          AND type = 'expense'
          AND DATE(created_at) = CURDATE()
      `, [walletId]);

      const usedToday = parseFloat(usage[0].total);
      const dailyLimit = parseFloat(limit.daily_payment_limit);

      res.json({
        currency_code: currency,
        per_payment_limit: parseFloat(limit.per_payment_limit),
        daily_payment_limit: dailyLimit,
        used_today: usedToday,
        remaining_today: Math.max(0, dailyLimit - usedToday),
      });

    } catch (error) {
      console.error('Get shared wallet limits error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // ── PUT /api/shared-wallets/:walletId/limits ───────────────────────────────
  app.put('/api/shared-wallets/:walletId/limits', async (req, res) => {
    try {
      const { walletId } = req.params;
      const { userId, per_payment_limit, daily_payment_limit } = req.body;

      if (!userId || per_payment_limit == null || daily_payment_limit == null) {
        return res.status(400).json({
          error: 'userId, per_payment_limit and daily_payment_limit are required'
        });
      }

      // Verify owner
      const [members] = await pool.execute(
        `SELECT role FROM shared_wallet_members
         WHERE wallet_id = ? AND user_id = ? AND role = 'owner'`,
        [walletId, userId]
      );
      if (members.length === 0) {
        return res.status(403).json({ error: 'Only the wallet owner can update limits' });
      }

      if (parseFloat(per_payment_limit) > parseFloat(daily_payment_limit)) {
        return res.status(400).json({
          error: 'Per-payment limit cannot exceed daily limit'
        });
      }

      // ✅ Use wallet_id (not id)
      const [wallets] = await pool.execute(
        'SELECT currency_code FROM shared_wallets WHERE wallet_id = ?',
        [walletId]
      );
      if (wallets.length === 0) {
        return res.status(404).json({ error: 'Wallet not found' });
      }
      const currency = wallets[0].currency_code;

      // Upsert
      await pool.execute(`
        INSERT INTO shared_wallet_limits (wallet_id, currency_code, per_payment_limit, daily_payment_limit)
        VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE
          per_payment_limit   = VALUES(per_payment_limit),
          daily_payment_limit = VALUES(daily_payment_limit),
          updated_at          = NOW()
      `, [walletId, currency, per_payment_limit, daily_payment_limit]);

      res.json({
        success: true,
        message: 'Payment limits updated',
        per_payment_limit: parseFloat(per_payment_limit),
        daily_payment_limit: parseFloat(daily_payment_limit),
      });

    } catch (error) {
      console.error('Update shared wallet limits error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // ── LIMIT CHECK HELPER ─────────────────────────────────────────────────────
  // Call this inside your existing expense route before deducting balance.
  // Returns null if OK, or an error string if blocked.
  async function checkSharedWalletPayLimit(pool, walletId, amount) {
    try {
      // ✅ Use wallet_id (not id)
      const [wallets] = await pool.execute(
        'SELECT currency_code FROM shared_wallets WHERE wallet_id = ?',
        [walletId]
      );
      if (wallets.length === 0) return 'Wallet not found';

      const currency = wallets[0].currency_code;
      const defaults = getDefaultLimits(currency);

      const [limits] = await pool.execute(
        'SELECT * FROM shared_wallet_limits WHERE wallet_id = ? AND currency_code = ?',
        [walletId, currency]
      );

      const perLimit = limits.length > 0
        ? parseFloat(limits[0].per_payment_limit)
        : defaults.per_payment;
      const dailyLimit = limits.length > 0
        ? parseFloat(limits[0].daily_payment_limit)
        : defaults.daily_payment;

      if (parseFloat(amount) > perLimit) {
        return `Amount exceeds per-payment limit of ${perLimit} ${currency}`;
      }

      const [usage] = await pool.execute(`
        SELECT COALESCE(SUM(amount), 0) AS total
        FROM shared_wallet_transactions
        WHERE wallet_id = ?
          AND type = 'expense'
          AND DATE(created_at) = CURDATE()
      `, [walletId]);

      const usedToday = parseFloat(usage[0].total);
      if (usedToday + parseFloat(amount) > dailyLimit) {
        const remaining = Math.max(0, dailyLimit - usedToday);
        return `Daily payment limit reached. Remaining today: ${remaining.toFixed(2)} ${currency}`;
      }

      return null; // ✅ OK
    } catch (e) {
      return `Limit check error: ${e.message}`;
    }
  }

  return { checkSharedWalletPayLimit };
}

module.exports = { setupSharedWalletLimitRoutes };


