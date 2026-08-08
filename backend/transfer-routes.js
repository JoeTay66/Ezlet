function setupTransferRoutes(app, pool) {

  // ─── GET search users by phone or email ───────────────────────────────────
  app.get('/api/search/users', async (req, res) => {
    try {
      const { q } = req.query;

      if (!q || q.trim().length < 3) {
        return res.status(400).json({
          success: false,
          error: 'Search query must be at least 3 characters'
        });
      }

      const searchTerm = `%${q.trim()}%`;

      const [users] = await pool.execute(`
        SELECT id, username, email, phone_number, country
        FROM users
        WHERE (email LIKE ? OR phone_number LIKE ? OR username LIKE ?)
          AND is_active = TRUE
        LIMIT 10
      `, [searchTerm, searchTerm, searchTerm]);

      res.json({
        success: true,
        data: {
          users: users.map(u => ({
            id: u.id,
            username: u.username,
            email: u.email,
            phone_number: u.phone_number,
            country: u.country
          }))
        }
      });

    } catch (error) {
      console.error('Error searching users:', error);
      res.status(500).json({ success: false, error: 'Failed to search users' });
    }
  });

  // ─── POST send money between users ────────────────────────────────────────
  app.post('/api/transfers', async (req, res) => {
    const {
      from_user_id,
      to_user_id,
      send_currency,
      receive_currency,
      send_amount,
      receive_amount,
      exchange_rate,
      description,
      fee_amount
    } = req.body;

    if (!from_user_id || !to_user_id || !send_currency || !receive_currency ||
      !send_amount || !receive_amount) {
      return res.status(400).json({ success: false, error: 'Missing required fields' });
    }

    if (from_user_id === to_user_id) {
      return res.status(400).json({ success: false, error: 'Cannot send money to yourself' });
    }

    const sendAmt = parseFloat(send_amount);
    const receiveAmt = parseFloat(receive_amount);
    // transferFee is stored for record-keeping only — it is NOT deducted from
    // the sender's balance because the fee has already been deducted on the
    // receive side (receiveAmt = gross - fee).
    const transferFee = parseFloat(fee_amount || 0);

    if (sendAmt <= 0 || receiveAmt <= 0) {
      return res.status(400).json({ success: false, error: 'Amount must be greater than 0' });
    }

    const connection = await pool.getConnection();
    await connection.beginTransaction();

    try {
      // 1. Check sender exists
      const [senderCheck] = await connection.execute(
        'SELECT id, username FROM users WHERE id = ? AND is_active = TRUE',
        [from_user_id]
      );
      if (senderCheck.length === 0) throw new Error('Sender not found');

      // 2. Check recipient exists
      const [recipientCheck] = await connection.execute(
        'SELECT id, username FROM users WHERE id = ? AND is_active = TRUE',
        [to_user_id]
      );
      if (recipientCheck.length === 0) throw new Error('Recipient not found');

      const senderUsername = senderCheck[0].username;
      const recipientUsername = recipientCheck[0].username;

      // 3. Check recipient has the receive_currency wallet
      const [recipientCurrencyCheck] = await connection.execute(
        `SELECT balance FROM user_currency_accounts
         WHERE user_id = ? AND currency_code = ? AND is_active = TRUE`,
        [to_user_id, receive_currency]
      );
      if (recipientCurrencyCheck.length === 0) {
        throw new Error(
          `Recipient does not have a ${receive_currency} wallet. Ask them to add a ${receive_currency} account first.`
        );
      }

      // 4. Transfer limit check
      const [limits] = await connection.execute(
        'SELECT * FROM user_currency_limits WHERE user_id = ? AND currency_code = ?',
        [from_user_id, send_currency]
      );
      if (limits.length > 0) {
        const userLimit = limits[0];
        const perTransferLimit = parseFloat(userLimit.per_transfer_limit);
        const dailyLimit = parseFloat(userLimit.daily_transfer_limit);

        if (sendAmt > perTransferLimit) {
          throw new Error(`Exceeds Per-Transaction Limit of ${perTransferLimit} ${send_currency}.`);
        }

        const [todayUsage] = await connection.execute(`
          SELECT SUM(amount) as total
          FROM user_transfers
          WHERE from_user_id = ? AND currency_code = ? AND DATE(completed_at) = CURDATE()
        `, [from_user_id, send_currency]);

        const currentDailyTotal = parseFloat(todayUsage[0].total || 0);
        if ((currentDailyTotal + sendAmt) > dailyLimit) {
          throw new Error(`Daily limit exceeded.`);
        }
      }

      // 5. Check and deduct sender balance
      // Sender pays sendAmt only — fee is already deducted from receiveAmt.
      const [senderAccount] = await connection.execute(`
        SELECT balance FROM user_currency_accounts
        WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
      `, [from_user_id, send_currency]);

      if (senderAccount.length === 0)
        throw new Error(`Sender does not have a ${send_currency} account`);

      const senderBalanceBefore = parseFloat(senderAccount[0].balance);

      if (senderBalanceBefore < sendAmt) {
        throw new Error(
          `Insufficient balance. You need ${sendAmt.toFixed(2)} ${send_currency}.`
        );
      }

      const senderBalanceAfter = senderBalanceBefore - sendAmt;

      await connection.execute(`
        UPDATE user_currency_accounts SET balance = ?, updated_at = NOW()
        WHERE user_id = ? AND currency_code = ?
      `, [senderBalanceAfter, from_user_id, send_currency]);

      // 6. Credit recipient (account already confirmed to exist)
      const recipientBalanceBefore = parseFloat(recipientCurrencyCheck[0].balance);
      const recipientBalanceAfter = recipientBalanceBefore + receiveAmt;

      await connection.execute(`
        UPDATE user_currency_accounts SET balance = balance + ?, updated_at = NOW()
        WHERE user_id = ? AND currency_code = ?
      `, [receiveAmt, to_user_id, receive_currency]);

      // 7. Generate IDs and descriptions
      const referenceId = `TXF-${Date.now()}-${Math.random().toString(36).substr(2, 6).toUpperCase()}`;
      const note = (description || 'Fund Transfer').trim();
      const senderDesc = `Sent to ${recipientUsername} | ${note}`;
      const recipientDesc = `Received from ${senderUsername} | ${note}`;

      // 8. Insert transfer record (transferFee stored for display only)
      await connection.execute(`
        INSERT INTO user_transfers
          (from_user_id, to_user_id, currency_code, amount, exchange_rate,
           converted_amount, converted_currency, transfer_fee, status, description, reference_id, completed_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'completed', ?, ?, NOW())
      `, [
        from_user_id, to_user_id, send_currency, sendAmt,
        parseFloat(exchange_rate), receiveAmt, receive_currency,
        transferFee, note, referenceId
      ]);

      // 9. Sender transaction record
      // created_at = NOW() + 2s so it sorts AFTER any preceding conversion records
      await connection.execute(`
        INSERT INTO user_transactions
          (user_id, currency_code, transaction_type, amount, fee_amount,
           balance_before, balance_after, description, reference_id, created_at)
        VALUES (?, ?, 'transfer_out', ?, ?, ?, ?, ?, ?, NOW() + INTERVAL 2 SECOND)
      `, [
        from_user_id, send_currency, sendAmt,
        transferFee,   // stored for display, not deducted
        senderBalanceBefore, senderBalanceAfter,
        senderDesc, referenceId
      ]);

      // 10. Recipient transaction record
      await connection.execute(`
        INSERT INTO user_transactions
          (user_id, currency_code, transaction_type, amount,
           balance_before, balance_after, description, reference_id, created_at)
        VALUES (?, ?, 'transfer_in', ?, ?, ?, ?, ?, NOW() + INTERVAL 2 SECOND)
      `, [
        to_user_id, receive_currency, receiveAmt,
        recipientBalanceBefore, recipientBalanceAfter,
        recipientDesc, referenceId
      ]);

      await connection.commit();

      try {
        await connection.execute(`
          INSERT INTO user_notifications (user_id, title, body, type)
          VALUES (?, ?, ?, 'transfer_in')
        `, [
          to_user_id,
          'Ka-ching! Incoming Money.',
          `${receive_currency} ${receiveAmt.toFixed(2)} received from ${senderUsername} for ${note}`
        ]);
      } catch (notifErr) {
        console.log('⚠️ Recipient notification insert failed (non-fatal):', notifErr.message);
      }

      res.json({
        success: true,
        message: 'Transfer completed successfully',
        data: {
          reference_id: referenceId,
          sender_new_balance: senderBalanceAfter,
          completed_at: new Date().toISOString()
        }
      });

    } catch (error) {
      await connection.rollback();
      console.error('Transfer failed:', error.message);
      res.status(400).json({ success: false, error: error.message || 'Transfer failed' });
    } finally {
      connection.release();
    }
  });

  console.log('Transfer routes setup complete');
}

module.exports = { setupTransferRoutes };