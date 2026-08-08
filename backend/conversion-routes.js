function setupConversionRoutes(app, pool) {

  // POST /api/conversions
  app.post('/api/conversions', async (req, res) => {
    const conn = await pool.getConnection();
    try {
      const {
        from_user_id,
        from_currency,
        to_currency,
        from_amount,
        to_amount,
        fee_amount,
        exchange_rate,
        fee_rate,
      } = req.body;

      // Log exactly what Flutter sent — for debugging precision issues
      console.log('[conversion] received:', {
        from_amount, to_amount, fee_amount, exchange_rate, fee_rate
      });

      if (!from_user_id || !from_currency || !to_currency || !from_amount) {
        return res.status(400).json({ error: 'Missing required fields' });
      }
      if (from_currency === to_currency) {
        return res.status(400).json({ error: 'Cannot convert to the same currency' });
      }

      const fromAmt = parseFloat(from_amount);
      const rate    = parseFloat(exchange_rate) || 0;

      if (fromAmt <= 0 || rate <= 0) {
        return res.status(400).json({ error: 'Invalid amount or exchange rate' });
      }

      // ── Use EXACTLY what Flutter computed and sent — no server-side recalculation ──
      // Flutter already applied trunc4 (floor to 4dp) to gross, fee, net.
      // We just parse and store them as-is.
      const netTrunc   = parseFloat(to_amount);
      const feeTrunc   = parseFloat(fee_amount);
      const grossTrunc = parseFloat((netTrunc + feeTrunc).toFixed(4));

      console.log('[conversion] using net=%s fee=%s gross=%s', netTrunc, feeTrunc, grossTrunc);

      if (isNaN(netTrunc) || netTrunc <= 0) {
        return res.status(400).json({ error: 'Invalid to_amount' });
      }

      await conn.beginTransaction();

      // Check sender balance
      const [fromAccRows] = await conn.execute(
        'SELECT balance FROM user_currency_accounts WHERE user_id = ? AND currency_code = ? AND is_active = TRUE FOR UPDATE',
        [from_user_id, from_currency]
      );
      if (fromAccRows.length === 0) {
        await conn.rollback();
        return res.status(404).json({ error: `No active ${from_currency} account found` });
      }
      const fromBalance = parseFloat(fromAccRows[0].balance);
      if (fromBalance < fromAmt) {
        await conn.rollback();
        return res.status(400).json({ error: 'Insufficient balance', available: fromBalance, required: fromAmt });
      }

      const newFromBalance = fromBalance - fromAmt;
      await conn.execute(
        'UPDATE user_currency_accounts SET balance = ?, updated_at = NOW() WHERE user_id = ? AND currency_code = ?',
        [newFromBalance, from_user_id, from_currency]
      );

      const [toAccRows] = await conn.execute(
        'SELECT balance FROM user_currency_accounts WHERE user_id = ? AND currency_code = ? AND is_active = TRUE FOR UPDATE',
        [from_user_id, to_currency]
      );
      const toBalBefore  = toAccRows.length === 0 ? 0 : parseFloat(toAccRows[0].balance);
      const newToBalance = toBalBefore + netTrunc;

      if (toAccRows.length === 0) {
        await conn.execute(
          'INSERT INTO user_currency_accounts (user_id, currency_code, balance, is_default, is_active) VALUES (?, ?, ?, FALSE, TRUE)',
          [from_user_id, to_currency, netTrunc]
        );
      } else {
        await conn.execute(
          'UPDATE user_currency_accounts SET balance = ?, updated_at = NOW() WHERE user_id = ? AND currency_code = ?',
          [newToBalance, from_user_id, to_currency]
        );
      }

      const refId = `CVT-${Date.now()}-${Math.random().toString(36).substr(2, 6).toUpperCase()}`;

      // conversion_out: "Conversion | To: USD | Rate: 1 MYR = 0.252200 USD | Fee: 0.0315 USD"
      await conn.execute(
        `INSERT INTO user_transactions
          (user_id, currency_code, transaction_type, amount, fee_amount, balance_before, balance_after, description, reference_id, payment_processor)
         VALUES (?, ?, 'conversion', ?, ?, ?, ?, ?, ?, 'internal')`,
        [
          from_user_id, from_currency, fromAmt,
          feeTrunc,
          fromBalance, newFromBalance,
          `Conversion | To: ${to_currency} | Rate: 1 ${from_currency} = ${rate.toFixed(6)} ${to_currency} | Fee: ${feeTrunc.toFixed(4)} ${to_currency}`,
          refId,
        ]
      );

      // conversion_in: "Conversion | From: MYR | Rate: 1 MYR = 0.252200 USD | Gross: 1.2610 USD"
      // created_at = NOW() + 1s so it always sorts AFTER conversion_out in transaction list
      await conn.execute(
        `INSERT INTO user_transactions
          (user_id, currency_code, transaction_type, amount, fee_amount, balance_before, balance_after, description, reference_id, payment_processor, created_at)
         VALUES (?, ?, 'conversion', ?, ?, ?, ?, ?, ?, 'internal', NOW() + INTERVAL 1 SECOND)`,
        [
          from_user_id, to_currency, netTrunc,
          feeTrunc,
          toBalBefore, newToBalance,
          `Conversion | From: ${from_currency} | Rate: 1 ${from_currency} = ${rate.toFixed(6)} ${to_currency} | Gross: ${grossTrunc.toFixed(4)} ${to_currency}`,
          refId,
        ]
      );

      await conn.commit();

      res.json({
        success: true,
        reference_id: refId,
        from_currency,
        to_currency,
        from_amount: fromAmt,
        to_amount: netTrunc,
        fee_amount: feeTrunc,
        gross_amount: grossTrunc,
        exchange_rate: rate,
        new_from_balance: newFromBalance,
        new_to_balance: newToBalance,
      });

    } catch (err) {
      await conn.rollback();
      console.error('Conversion error:', err);
      res.status(500).json({ error: err.message });
    } finally {
      conn.release();
    }
  });

}

module.exports = { setupConversionRoutes };