const Anthropic = require('@anthropic-ai/sdk');
const multer = require('multer');
const fs = require('fs');
const path = require('path');

const anthropic = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY });
const upload = multer({ dest: '/tmp/receipts/' });

const RECEIPT_DIR = path.join(__dirname, 'public/receipts');
if (!fs.existsSync(RECEIPT_DIR)) fs.mkdirSync(RECEIPT_DIR, { recursive: true });

function setupSplitBillRoutes(app, pool) {

  // ── CREATE BILL ─────────────────────────────────────────────────────────────
  app.post('/api/split-bills', async (req, res) => {
    const { userId, title, currencyCode, items, serviceChargePct = 0, taxPct = 0, invitedUserIds = [], receiptImageUrl = null } = req.body;

    if (!userId || !title || !currencyCode || !items?.length) {
      return res.status(400).json({ error: 'userId, title, currencyCode, items required' });
    }

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      const billId = `SB-${Date.now()}-${Math.random().toString(36).substr(2, 6).toUpperCase()}`;

      const subtotal = items.reduce((s, item) => s + (parseFloat(item.price) * parseInt(item.quantity || 1)), 0);
      const scAmt = subtotal * (parseFloat(serviceChargePct) / 100);
      const taxAmt = (subtotal + scAmt) * (parseFloat(taxPct) / 100);
      const total = subtotal + scAmt + taxAmt;

      await conn.query(
        `INSERT INTO split_bills (bill_id, created_by, title, currency_code, total_amount, service_charge_pct, tax_pct, status, receipt_image)
         VALUES (?, ?, ?, ?, ?, ?, ?, 'open', ?)`,
        [billId, userId, title, currencyCode, total, serviceChargePct, taxPct, receiptImageUrl]
      );

      for (const item of items) {
        await conn.query(
          `INSERT INTO split_bill_items (bill_id, name, price, quantity) VALUES (?, ?, ?, ?)`,
          [billId, item.name, parseFloat(item.price), parseInt(item.quantity || 1)]
        );
      }

      await conn.query(
        `INSERT INTO split_bill_members (bill_id, user_id, amount_owed, status) VALUES (?, ?, 0, 'paid')`,
        [billId, userId]
      );

      for (const invitedId of invitedUserIds) {
        if (invitedId !== userId) {
          await conn.query(
            `INSERT INTO split_bill_members (bill_id, user_id, amount_owed, status) VALUES (?, ?, 0, 'pending')`,
            [billId, invitedId]
          );
        }
      }

      for (const invitedId of invitedUserIds) {
        if (invitedId !== userId) {
          try {
            await conn.query(
              `INSERT INTO user_notifications (user_id, title, body, type)
               VALUES (?, ?, ?, 'split_bill_invite')`,
              [invitedId, 'Split Bill Invitation',
                `You've been invited to split "${title}" bill.`]
            );
          } catch (_) { }
        }
      }
      await conn.commit();
      res.json({ success: true, billId });
    } catch (err) {
      await conn.rollback();
      console.error('Create split bill error:', err);
      res.status(500).json({ error: 'Failed to create split bill' });
    } finally {
      conn.release();
    }
  });

  // ── SCAN RECEIPT ────────────────────────────────────────────────────────────
  app.post('/api/split-bills/scan-receipt', upload.single('receipt'), async (req, res) => {
    if (!req.file) return res.status(400).json({ error: 'No image uploaded' });

    try {
      const imageBuffer = fs.readFileSync(req.file.path);
      const base64Image = imageBuffer.toString('base64');
      const mimeType = req.file.mimetype || 'image/jpeg';

      const ext = mimeType.split('/')[1] || 'jpg';
      const receiptFilename = `receipt_${Date.now()}_${Math.random().toString(36).substr(2, 6)}.${ext}`;
      const receiptPath = path.join(RECEIPT_DIR, receiptFilename);
      fs.copyFileSync(req.file.path, receiptPath);
      const receiptImageUrl = `/receipts/${receiptFilename}`;

      const message = await anthropic.messages.create({
        model: 'claude-opus-4-5',
        max_tokens: 1024,
        messages: [{
          role: 'user',
          content: [
            {
              type: 'image',
              source: { type: 'base64', media_type: mimeType, data: base64Image }
            },
            {
              type: 'text',
              text: `Analyze this receipt image and extract all information. Return ONLY valid JSON, no markdown, no explanation:
{
  "title": "restaurant or store name",
  "items": [
    { "name": "item name", "price": 0.00, "quantity": 1 }
  ],
  "service_charge_pct": 0,
  "tax_pct": 0,
  "subtotal": 0.00,
  "total": 0.00,
  "currency": "MYR"
}

Rules:
- Extract every line item with its price and quantity
- If quantity is not shown, assume 1
- Look for "service charge", "servis", "SC" keywords for service charge percentage
- Look for "tax", "GST", "SST", "VAT" keywords for tax percentage
- If service charge or tax is shown as amount (not %), calculate percentage from subtotal
- Return percentages as numbers (e.g. 10 for 10%)
- Prices should be numbers without currency symbols
- If currency not shown, use MYR as default`
            }
          ]
        }]
      });

      fs.unlinkSync(req.file.path);

      const raw = message.content[0].text.trim();
      const cleaned = raw.replace(/```json|```/g, '').trim();
      const parsed = JSON.parse(cleaned);

      res.json({ success: true, data: parsed, receiptImageUrl });
    } catch (err) {
      if (req.file?.path) {
        try { fs.unlinkSync(req.file.path); } catch (_) { }
      }
      console.error('Receipt scan error:', err);
      res.status(500).json({ error: 'Failed to scan receipt: ' + err.message });
    }
  });

  // ── GET USER'S BILLS ────────────────────────────────────────────────────────
  app.get('/api/split-bills/user/:userId', async (req, res) => {
    const { userId } = req.params;
    try {
      const [bills] = await pool.query(
        `SELECT sb.*, u.username AS creator_username,
                sbm.status      AS my_status,
                sbm.amount_owed AS my_amount_owed,

                (SELECT COUNT(*)
                 FROM split_bill_members
                 WHERE bill_id = sb.bill_id) AS member_count,

                (SELECT COUNT(*)
                 FROM split_bill_members
                 WHERE bill_id = sb.bill_id
                   AND user_id != sb.created_by
                   AND status = 'paid') AS paid_count,

                COALESCE(
                  (
                    SELECT ROUND(
                      (
                        SELECT COALESCE(SUM(sbi.price * sbis_c.quantity), 0)
                        FROM split_bill_item_selections sbis_c
                        JOIN split_bill_items sbi ON sbis_c.item_id = sbi.id
                        WHERE sbis_c.bill_id = sb.bill_id
                          AND sbis_c.user_id = sb.created_by
                      )
                      * (1 + sb.service_charge_pct / 100)
                      * (1 + sb.tax_pct / 100)
                    , 2)
                  ),
                  0
                ) AS creator_amount_owed,

                (SELECT COALESCE(SUM(sbm2.amount_owed), 0)
                 FROM split_bill_members sbm2
                 WHERE sbm2.bill_id = sb.bill_id
                   AND sbm2.user_id != sb.created_by
                   AND sbm2.status = 'paid') AS collected_amount,

                (SELECT JSON_ARRAYAGG(
                   JSON_OBJECT(
                     'user_id',     sbm2.user_id,
                     'username',    u3.username,
                     'amount_owed', sbm2.amount_owed,
                     'status',      sbm2.status
                   )
                 )
                 FROM split_bill_members sbm2
                 JOIN users u3 ON sbm2.user_id = u3.id
                 WHERE sbm2.bill_id = sb.bill_id
                   AND sbm2.user_id != sb.created_by
                ) AS members_detail,

                (SELECT JSON_ARRAYAGG(u2.username)
                 FROM split_bill_members sbm2
                 JOIN users u2 ON sbm2.user_id = u2.id
                 WHERE sbm2.bill_id = sb.bill_id
                ) AS member_usernames

         FROM split_bills sb
         JOIN split_bill_members sbm
           ON sb.bill_id = sbm.bill_id AND sbm.user_id = ?
         JOIN users u ON sb.created_by = u.id
         WHERE sb.status != 'cancelled'
         ORDER BY sb.created_at DESC`,
        [userId]
      );

      res.json(bills);
    } catch (err) {
      console.error('Get bills error:', err);
      res.status(500).json({ error: 'Failed to get bills' });
    }
  });

  // ── GET BILL DETAIL ─────────────────────────────────────────────────────────
  app.get('/api/split-bills/:billId', async (req, res) => {
    const { billId } = req.params;
    const { userId } = req.query;
    try {
      const [membership] = await pool.query(
        `SELECT * FROM split_bill_members WHERE bill_id = ? AND user_id = ?`,
        [billId, userId]
      );
      if (!membership.length) return res.status(403).json({ error: 'Not a member of this bill' });

      const [bills] = await pool.query(
        `SELECT sb.*, u.username AS creator_username
         FROM split_bills sb JOIN users u ON sb.created_by = u.id
         WHERE sb.bill_id = ?`, [billId]
      );
      if (!bills.length) return res.status(404).json({ error: 'Bill not found' });

      const [items] = await pool.query(
        `SELECT * FROM split_bill_items WHERE bill_id = ?`, [billId]
      );

      const [members] = await pool.query(
        `SELECT sbm.*, u.username, u.email
         FROM split_bill_members sbm JOIN users u ON sbm.user_id = u.id
         WHERE sbm.bill_id = ?`, [billId]
      );

      const [selections] = await pool.query(
        `SELECT * FROM split_bill_item_selections WHERE bill_id = ?`, [billId]
      );

      res.json({ bill: bills[0], items, members, selections });
    } catch (err) {
      console.error('Get bill detail error:', err);
      res.status(500).json({ error: 'Failed to get bill detail' });
    }
  });

  // ── SUBMIT ITEM SELECTIONS ──────────────────────────────────────────────────
  app.post('/api/split-bills/:billId/select-items', async (req, res) => {
    const { billId } = req.params;
    const { userId, selections } = req.body;

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      const [membership] = await conn.query(
        `SELECT * FROM split_bill_members WHERE bill_id = ? AND user_id = ?`,
        [billId, userId]
      );
      if (!membership.length) {
        await conn.rollback();
        return res.status(403).json({ error: 'Not a member' });
      }

      const [bills] = await conn.query(
        `SELECT * FROM split_bills WHERE bill_id = ?`, [billId]
      );
      const bill = bills[0];

      await conn.query(
        `DELETE FROM split_bill_item_selections WHERE bill_id = ? AND user_id = ?`,
        [billId, userId]
      );

      let mySubtotal = 0;
      for (const sel of selections) {
        if (sel.quantity <= 0) continue;

        const [items] = await conn.query(
          `SELECT * FROM split_bill_items WHERE id = ? AND bill_id = ?`,
          [sel.itemId, billId]
        );
        if (!items.length) continue;

        const item = items[0];
        const qty = Math.min(sel.quantity, item.quantity);

        await conn.query(
          `INSERT INTO split_bill_item_selections (bill_id, item_id, user_id, quantity)
           VALUES (?, ?, ?, ?)
           ON DUPLICATE KEY UPDATE quantity = ?`,
          [billId, sel.itemId, userId, qty, qty]
        );

        mySubtotal += parseFloat(item.price) * qty;
      }

      const scPct = parseFloat(bill.service_charge_pct) / 100;
      const taxPct = parseFloat(bill.tax_pct) / 100;
      const myScAmt = mySubtotal * scPct;
      const myTaxAmt = (mySubtotal + myScAmt) * taxPct;
      const myTotal = mySubtotal + myScAmt + myTaxAmt;

      await conn.query(
        `UPDATE split_bill_members SET amount_owed = ? WHERE bill_id = ? AND user_id = ?`,
        [Math.round(myTotal * 100) / 100, billId, userId]
      );

      await conn.commit();

      res.json({
        success: true,
        mySubtotal: Math.round(mySubtotal * 100) / 100,
        myServiceCharge: Math.round(myScAmt * 100) / 100,
        myTax: Math.round(myTaxAmt * 100) / 100,
        myTotal: Math.round(myTotal * 100) / 100,
      });
    } catch (err) {
      await conn.rollback();
      console.error('Select items error:', err);
      res.status(500).json({ error: 'Failed to save selections' });
    } finally {
      conn.release();
    }
  });

  // ── PAY BILL ────────────────────────────────────────────────────────────────
  app.post('/api/split-bills/:billId/pay', async (req, res) => {
    const { billId } = req.params;
    const { userId, source = 'personal', walletId = null } = req.body;

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      const [membership] = await conn.query(
        `SELECT * FROM split_bill_members WHERE bill_id = ? AND user_id = ? AND status = 'pending'`,
        [billId, userId]
      );
      if (!membership.length) {
        await conn.rollback();
        return res.status(400).json({ error: 'No pending payment or already paid' });
      }

      const amountOwed = parseFloat(membership[0].amount_owed);
      if (amountOwed <= 0) {
        await conn.rollback();
        return res.status(400).json({ error: 'No amount to pay. Please select your items first.' });
      }

      const [bills] = await conn.query(
        `SELECT * FROM split_bills WHERE bill_id = ?`, [billId]
      );
      const bill = bills[0];
      const currency = bill.currency_code;
      const creatorId = bill.created_by;

      // ── Fetch usernames for transaction descriptions ─────────────────────
      const [creatorUserRows] = await conn.query(
        `SELECT username FROM users WHERE id = ?`, [creatorId]
      );
      const creatorUsername = creatorUserRows[0]?.username ?? 'Owner';

      const [payerUserRows] = await conn.query(
        `SELECT username FROM users WHERE id = ?`, [userId]
      );
      const payerUsername = payerUserRows[0]?.username ?? 'Member';

      let sharedWalletName = null;

      if (source === 'shared_wallet') {
        if (!walletId) {
          await conn.rollback();
          return res.status(400).json({ error: 'walletId is required for shared wallet payment' });
        }

        const [wallet] = await conn.query(
          `SELECT * FROM shared_wallets WHERE wallet_id = ? AND status = 'active'`,
          [walletId]
        );
        if (!wallet.length) {
          await conn.rollback();
          return res.status(400).json({ error: 'Shared wallet not found or not active' });
        }
        if (wallet[0].currency_code !== currency) {
          await conn.rollback();
          return res.status(400).json({ error: `Shared wallet currency (${wallet[0].currency_code}) does not match bill currency (${currency})` });
        }
        if (parseFloat(wallet[0].balance) < amountOwed) {
          await conn.rollback();
          return res.status(400).json({ error: 'Insufficient shared wallet balance' });
        }

        sharedWalletName = wallet[0].name;

        await conn.query(
          `UPDATE shared_wallets SET balance = balance - ? WHERE wallet_id = ?`,
          [amountOwed, walletId]
        );

        const refId = `SWE-${Date.now()}-${Math.random().toString(36).substr(2, 4).toUpperCase()}`;
        await conn.query(
          `INSERT INTO shared_wallet_transactions (wallet_id, user_id, type, amount, description, reference_id)
           VALUES (?, ?, 'expense', ?, ?, ?)`,
          [walletId, userId, amountOwed, `Split bill: ${bill.title}`, refId]
        );

      } else {
        // ── Member pays from personal wallet ────────────────────────────────
        const [payerAcc] = await conn.query(
          `SELECT * FROM user_currency_accounts WHERE user_id = ? AND currency_code = ? AND is_active = 1`,
          [userId, currency]
        );
        if (!payerAcc.length || parseFloat(payerAcc[0].balance) < amountOwed) {
          await conn.rollback();
          return res.status(400).json({ error: 'Insufficient personal balance' });
        }

        const payerBalBefore = parseFloat(payerAcc[0].balance);
        const payerBalAfter = payerBalBefore - amountOwed;

        await conn.query(
          `UPDATE user_currency_accounts SET balance = balance - ? WHERE user_id = ? AND currency_code = ?`,
          [amountOwed, userId, currency]
        );

        // Member transaction: "Transfer to {ownerName} · {billTitle}"
        await conn.query(
          `INSERT INTO user_transactions (user_id, transaction_type, amount, currency_code, description, balance_before, balance_after)
           VALUES (?, 'transfer_out', ?, ?, ?, ?, ?)`,
          [userId, amountOwed, currency,
            `Transfer to ${creatorUsername} · ${bill.title}`,
            payerBalBefore, payerBalAfter]
        );
      }

      // ── Owner receives payment ───────────────────────────────────────────
      const [creatorAcc] = await conn.query(
        `SELECT * FROM user_currency_accounts WHERE user_id = ? AND currency_code = ? AND is_active = 1`,
        [creatorId, currency]
      );
      if (creatorAcc.length) {
        const creatorBalBefore = parseFloat(creatorAcc[0].balance);
        const creatorBalAfter = creatorBalBefore + amountOwed;

        await conn.query(
          `UPDATE user_currency_accounts SET balance = balance + ? WHERE user_id = ? AND currency_code = ?`,
          [amountOwed, creatorId, currency]
        );

        // Owner transaction: "Received from {memberName} · {billTitle}"
        await conn.query(
          `INSERT INTO user_transactions (user_id, transaction_type, amount, currency_code, description, balance_before, balance_after)
           VALUES (?, 'transfer_in', ?, ?, ?, ?, ?)`,
          [creatorId, amountOwed, currency,
            `Received from ${payerUsername} · ${bill.title}`,
            creatorBalBefore, creatorBalAfter]
        );
      }

      await conn.query(
        `UPDATE split_bill_members SET status = 'paid', paid_at = NOW() WHERE bill_id = ? AND user_id = ?`,
        [billId, userId]
      );

      const [pending] = await conn.query(
        `SELECT COUNT(*) AS cnt FROM split_bill_members
         WHERE bill_id = ? AND status = 'pending' AND user_id != ?`,
        [billId, creatorId]
      );
      if (pending[0].cnt === 0) {
        await conn.query(
          `UPDATE split_bills SET status = 'settled' WHERE bill_id = ?`, [billId]
        );
      }

      await conn.commit();
      // ── Notifications ────────────────────────────────────────────────────────
      try {
        await pool.query(
          `INSERT INTO user_notifications (user_id, title, body, type)
     VALUES (?, ?, ?, 'split_bill_received')`,
          [
            creatorId,
            'Ka-ching! Incoming Money',
            `${currency} ${amountOwed.toFixed(2)} received from ${payerUsername} for "${bill.title}".`
          ]
        );
      } catch (notifErr) {
        console.log('⚠️ Split bill notification insert failed (non-fatal):', notifErr.message);
      }

      // ── Notify shared wallet members if paid via shared wallet ───────────────
      if (source === 'shared_wallet' && walletId && sharedWalletName) {
        try {
          const [swMembers] = await pool.query(
            `SELECT swm.user_id
       FROM shared_wallet_members swm
       WHERE swm.wallet_id = ?
         AND swm.status = 'active'
         AND swm.user_id != ?`,
            [walletId, userId]
          );

          for (const member of swMembers) {
            await pool.query(
              `INSERT INTO shared_wallet_notifications
           (wallet_id, user_id, title, body, type, is_read, created_at)
         VALUES (?, ?, ?, ?, ?, 0, NOW())`,
              [
                walletId,
                member.user_id,
                'Payment Successful',
                `${payerUsername} have paid ${currency} ${amountOwed.toFixed(2)} for split bill "${bill.title}" using ${sharedWalletName}.`,
                'expense',
              ]
            );
          }
        } catch (swNotifErr) {
          console.log('⚠️ Shared wallet notify failed (non-fatal):', swNotifErr.message);
        }
      }

      res.json({ success: true, amountPaid: amountOwed });
    } catch (err) {
      await conn.rollback();
      console.error('Pay bill error:', err);
      res.status(500).json({ error: 'Failed to process payment' });
    } finally {
      conn.release();
    }
  });

  // ── GET PAYMENT OPTIONS ─────────────────────────────────────────────────────
  app.get('/api/split-bills/:billId/payment-options/:userId', async (req, res) => {
    const { billId, userId } = req.params;
    try {
      const [bills] = await pool.query(
        `SELECT currency_code FROM split_bills WHERE bill_id = ?`, [billId]
      );
      if (!bills.length) return res.status(404).json({ error: 'Bill not found' });
      const currency = bills[0].currency_code;

      const [personalAcc] = await pool.query(
        `SELECT balance FROM user_currency_accounts
         WHERE user_id = ? AND currency_code = ? AND is_active = 1`,
        [userId, currency]
      );

      const [sharedWallets] = await pool.query(
        `SELECT sw.wallet_id, sw.name, sw.balance
         FROM shared_wallets sw
         JOIN shared_wallet_members swm ON sw.wallet_id = swm.wallet_id
         WHERE swm.user_id = ? AND swm.status = 'active'
           AND sw.currency_code = ? AND sw.status = 'active'`,
        [userId, currency]
      );

      res.json({
        currency,
        personalBalance: personalAcc.length ? parseFloat(personalAcc[0].balance) : 0,
        sharedWallets: sharedWallets.map(w => ({
          walletId: w.wallet_id,
          name: w.name,
          balance: parseFloat(w.balance),
        })),
      });
    } catch (err) {
      console.error('Payment options error:', err);
      res.status(500).json({ error: 'Failed to get payment options' });
    }
  });

  // ── INVITE USER TO BILL ─────────────────────────────────────────────────────
  app.post('/api/split-bills/:billId/invite', async (req, res) => {
    const { billId } = req.params;
    const { userId, invitedUserId } = req.body;

    const conn = await pool.getConnection();
    try {
      const [bill] = await conn.query(
        `SELECT * FROM split_bills WHERE bill_id = ? AND created_by = ?`,
        [billId, userId]
      );
      if (!bill.length) {
        conn.release();
        return res.status(403).json({ error: 'Only creator can invite' });
      }

      const [existing] = await conn.query(
        `SELECT * FROM split_bill_members WHERE bill_id = ? AND user_id = ?`,
        [billId, invitedUserId]
      );
      if (existing.length) {
        conn.release();
        return res.status(400).json({ error: 'User already in this bill' });
      }

      await conn.query(
        `INSERT INTO split_bill_members (bill_id, user_id, amount_owed, status) VALUES (?, ?, 0, 'pending')`,
        [billId, invitedUserId]
      );

      try {
        const [bills] = await conn.query(
          `SELECT title FROM split_bills WHERE bill_id = ?`, [billId]
        );
        await conn.query(
          `INSERT INTO user_notifications (user_id, title, body, type)
           VALUES (?, ?, ?, 'split_bill_invite')`,
          [
            invitedUserId,
            'Split Bill Invitation',
            `You've been invited to split "${bills[0]?.title ?? 'a bill'}".`
          ]
        );
      } catch (_) { }
      conn.release();
      res.json({ success: true });
    } catch (err) {
      conn.release();
      console.error('Invite to bill error:', err);
      res.status(500).json({ error: 'Failed to invite user' });
    }
  });

  // ── CANCEL BILL (with auto-refund) ──────────────────────────────────────────
  app.post('/api/split-bills/:billId/cancel', async (req, res) => {
    const { billId } = req.params;
    const { userId } = req.body;

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      const [bills] = await conn.query(
        `SELECT * FROM split_bills WHERE bill_id = ? AND created_by = ? AND status = 'open'`,
        [billId, userId]
      );
      if (!bills.length) {
        await conn.rollback();
        return res.status(403).json({ error: 'Cannot cancel this bill' });
      }
      const bill = bills[0];
      const currency = bill.currency_code;

      // ── Fetch creator username for refund descriptions ───────────────────
      const [creatorUserRows] = await conn.query(
        `SELECT username FROM users WHERE id = ?`, [userId]
      );
      const creatorUsername = creatorUserRows[0]?.username ?? 'Owner';

      // Find all non-creator members who have already paid
      const [paidMembers] = await conn.query(
        `SELECT sbm.*, u.username AS member_username
         FROM split_bill_members sbm
         JOIN users u ON sbm.user_id = u.id
         WHERE sbm.bill_id = ? AND sbm.user_id != ? AND sbm.status = 'paid'`,
        [billId, userId]
      );

      console.log(`[Cancel] Bill: ${billId}, paid members found: ${paidMembers.length}`);

      const refundedMembers = [];

      for (const member of paidMembers) {
        const refundAmount = Number(member.amount_owed);
        const memberUsername = member.member_username ?? 'Member';

        console.log(`[Cancel] Refunding ${memberUsername} (${member.user_id}): ${refundAmount} ${currency}`);

        if (!refundAmount || refundAmount <= 0) {
          console.log(`[Cancel] Skipping — zero or null amount`);
          continue;
        }

        // ── Deduct from creator's wallet ───────────────────────────────────
        const [creatorAcc] = await conn.query(
          `SELECT * FROM user_currency_accounts
           WHERE user_id = ? AND currency_code = ? AND is_active = 1`,
          [userId, currency]
        );
        if (!creatorAcc.length) {
          await conn.rollback();
          return res.status(400).json({ error: `Creator has no ${currency} wallet` });
        }

        const creatorBalBefore = Number(creatorAcc[0].balance);
        if (creatorBalBefore < refundAmount) {
          await conn.rollback();
          return res.status(400).json({
            error: `Creator balance (${creatorBalBefore}) is less than refund amount (${refundAmount})`
          });
        }
        const creatorBalAfter = creatorBalBefore - refundAmount;

        await conn.query(
          `UPDATE user_currency_accounts SET balance = balance - ?
           WHERE user_id = ? AND currency_code = ?`,
          [refundAmount, userId, currency]
        );

        // Creator transaction: "Transfer to {memberName} · Refund for {billTitle}"
        await conn.query(
          `INSERT INTO user_transactions
             (user_id, transaction_type, amount, currency_code, description, balance_before, balance_after)
           VALUES (?, 'transfer_out', ?, ?, ?, ?, ?)`,
          [userId, refundAmount, currency,
            `Transfer to ${memberUsername} · Refund for ${bill.title}`,
            creatorBalBefore, creatorBalAfter]
        );

        // ── Credit back to member's wallet ─────────────────────────────────
        const [memberAcc] = await conn.query(
          `SELECT * FROM user_currency_accounts
           WHERE user_id = ? AND currency_code = ? AND is_active = 1`,
          [member.user_id, currency]
        );
        if (!memberAcc.length) {
          console.log(`[Cancel] Member ${member.user_id} has no ${currency} wallet — skipping credit`);
        } else {
          const memberBalBefore = Number(memberAcc[0].balance);
          const memberBalAfter = memberBalBefore + refundAmount;

          await conn.query(
            `UPDATE user_currency_accounts SET balance = balance + ?
             WHERE user_id = ? AND currency_code = ?`,
            [refundAmount, member.user_id, currency]
          );

          // Member transaction: "Received from {ownerName} · Refund for {billTitle}"
          await conn.query(
            `INSERT INTO user_transactions
               (user_id, transaction_type, amount, currency_code, description, balance_before, balance_after)
             VALUES (?, 'transfer_in', ?, ?, ?, ?, ?)`,
            [member.user_id, refundAmount, currency,
            `Received from ${creatorUsername} · Refund for ${bill.title}`,
              memberBalBefore, memberBalAfter]
          );

          console.log(`[Cancel] Refund done for ${memberUsername}: ${memberBalBefore} → ${memberBalAfter}`);
        }

        refundedMembers.push({ userId: member.user_id, amount: refundAmount });
        try {
          await conn.query(
            `INSERT INTO user_notifications (user_id, title, body, type)
             VALUES (?, ?, ?, 'split_bill_refund')`,
            [
              member.user_id,
              'Refund Received',
              `${currency} ${refundAmount.toFixed(2)} has been refunded to you by ${creatorUsername} for "${bill.title}".`
            ]
          );
        } catch (notifErr) {
          console.log('⚠️ Refund notification insert failed (non-fatal):', notifErr.message);
        }

      }

      await conn.query(
        `UPDATE split_bills SET status = 'cancelled' WHERE bill_id = ?`,
        [billId]
      );

      await conn.commit();
      console.log(`[Cancel] Bill ${billId} cancelled. Refunds: ${refundedMembers.length}`);
      res.json({
        success: true,
        refundedCount: refundedMembers.length,
        refunds: refundedMembers,
      });
    } catch (err) {
      await conn.rollback();
      console.error('[Cancel] Error:', err);
      res.status(500).json({ error: err.message || 'Failed to cancel bill' });
    } finally {
      conn.release();
    }
  });

  console.log('✅ Split bill routes setup complete');
}

module.exports = { setupSplitBillRoutes };