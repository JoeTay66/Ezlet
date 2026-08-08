function setupUserCurrencyRoutes(app, pool) {

  // ─── GET user currency accounts ───────────────────────────────────────────
  app.get('/api/users/:userId/currencies', async (req, res) => {
    try {
      const { userId } = req.params;

      const [userCheck] = await pool.execute(
        'SELECT id FROM users WHERE id = ?',
        [userId]
      );
      if (userCheck.length === 0) {
        return res.status(404).json({ success: false, error: 'User not found' });
      }

      const [accounts] = await pool.execute(`
        SELECT currency_code, balance, is_default, created_at, updated_at
        FROM user_currency_accounts 
        WHERE user_id = ? AND is_active = TRUE
        ORDER BY is_default DESC, created_at ASC
      `, [userId]);

      res.json({
        success: true,
        data: {
          user_id: parseInt(userId),
          accounts: accounts.map(a => ({
            currency_code: a.currency_code,
            balance: parseFloat(a.balance),
            is_default: a.is_default,
            created_at: a.created_at,
            updated_at: a.updated_at
          }))
        }
      });

    } catch (error) {
      console.error('Error getting user currencies:', error);
      res.status(500).json({ success: false, error: 'Failed to get user currency accounts' });
    }
  });

  // ─── POST create or re-activate currency account ──────────────────────────
  app.post('/api/users/:userId/currencies', async (req, res) => {
    try {
      const { userId } = req.params;
      const { currency_code, initial_balance = 0, is_default = false } = req.body;

      if (!currency_code) {
        return res.status(400).json({ success: false, error: 'Currency code is required' });
      }

      const [userCheck] = await pool.execute('SELECT id FROM users WHERE id = ?', [userId]);
      if (userCheck.length === 0) {
        return res.status(404).json({ success: false, error: 'User not found' });
      }

      const [existing] = await pool.execute(
        'SELECT id, is_active FROM user_currency_accounts WHERE user_id = ? AND currency_code = ?',
        [userId, currency_code]
      );

      if (is_default) {
        await pool.execute(
          'UPDATE user_currency_accounts SET is_default = FALSE WHERE user_id = ?',
          [userId]
        );
      }

      if (existing.length > 0) {
        const isActive = existing[0].is_active === 1 || existing[0].is_active === true;

        if (!isActive) {
          await pool.execute(`
            UPDATE user_currency_accounts 
            SET is_active = TRUE, balance = ?, is_default = ?, updated_at = NOW()
            WHERE id = ?
          `, [initial_balance, is_default, existing[0].id]);

          return res.status(200).json({
            success: true,
            message: 'Account reactivated successfully',
            data: {
              currency_code,
              balance: parseFloat(initial_balance),
              is_default: !!is_default
            }
          });
        } else {
          return res.status(409).json({ success: false, error: 'Account already active' });
        }
      }

      const [result] = await pool.execute(`
        INSERT INTO user_currency_accounts (user_id, currency_code, balance, is_default, is_active) 
        VALUES (?, ?, ?, ?, TRUE)
      `, [userId, currency_code, initial_balance, is_default]);

      res.status(201).json({
        success: true,
        message: 'Account created successfully',
        data: {
          account_id: result.insertId,
          currency_code,
          balance: parseFloat(initial_balance),
          is_default: !!is_default
        }
      });

    } catch (error) {
      console.error('❌ SQL Error:', error);
      res.status(500).json({
        success: false,
        error: 'Failed to process currency account',
        debug: error.message
      });
    }
  });

  // ─── PUT update currency account ──────────────────────────────────────────
  app.put('/api/users/:userId/currencies/:currencyCode', async (req, res) => {
    try {
      const { userId, currencyCode } = req.params;
      const { balance, is_default } = req.body;
      const normalizedCurrency = currencyCode.toUpperCase();

      const [userCheck] = await pool.execute(
        'SELECT id FROM users WHERE id = ?',
        [userId]
      );
      if (userCheck.length === 0) {
        return res.status(404).json({ success: false, error: 'User not found' });
      }

      const [anyRecord] = await pool.execute(
        'SELECT id, is_active FROM user_currency_accounts WHERE user_id = ? AND currency_code = ?',
        [userId, normalizedCurrency]
      );

      if (anyRecord.length === 0) {
        await pool.execute(`
          INSERT INTO user_currency_accounts (user_id, currency_code, balance, is_default, is_active)
          VALUES (?, ?, 0, FALSE, TRUE)
        `, [userId, normalizedCurrency]);
      } else if (anyRecord[0].is_active === 0 || anyRecord[0].is_active === false) {
        await pool.execute(`
          UPDATE user_currency_accounts 
          SET is_active = TRUE, updated_at = NOW()
          WHERE user_id = ? AND currency_code = ?
        `, [userId, normalizedCurrency]);
      }

      const updateFields = [];
      const updateValues = [];

      if (balance !== undefined) {
        updateFields.push('balance = ?');
        updateValues.push(balance);
      }

      if (is_default !== undefined) {
        if (is_default) {
          await pool.execute(`
            UPDATE user_currency_accounts 
            SET is_default = FALSE 
            WHERE user_id = ? AND currency_code != ? AND is_active = TRUE
          `, [userId, normalizedCurrency]);
        }
        updateFields.push('is_default = ?');
        updateValues.push(is_default);
      }

      if (updateFields.length === 0) {
        return res.status(400).json({ success: false, error: 'No fields to update' });
      }

      updateFields.push('updated_at = NOW()');
      updateValues.push(userId, normalizedCurrency);

      await pool.execute(`
        UPDATE user_currency_accounts 
        SET ${updateFields.join(', ')} 
        WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
      `, updateValues);

      const [updatedAccount] = await pool.execute(`
        SELECT currency_code, balance, is_default, updated_at
        FROM user_currency_accounts 
        WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
      `, [userId, normalizedCurrency]);

      res.json({
        success: true,
        message: 'Currency account updated successfully',
        data: {
          user_id: parseInt(userId),
          currency_code: updatedAccount[0].currency_code,
          balance: parseFloat(updatedAccount[0].balance),
          is_default: updatedAccount[0].is_default,
          updated_at: updatedAccount[0].updated_at
        }
      });

    } catch (error) {
      console.error('Error updating currency account:', error);
      res.status(500).json({ success: false, error: 'Failed to update currency account' });
    }
  });

  // ─── POST add money ────────────────────────────────────────────────────────
  app.post('/api/users/:userId/currencies/:currencyCode/add', async (req, res) => {
    try {
      const { userId, currencyCode } = req.params;
      const { amount, transaction_type = 'deposit', description } = req.body;

      if (!amount || amount <= 0) {
        return res.status(400).json({ success: false, error: 'Valid amount is required' });
      }

      const connection = await pool.getConnection();
      await connection.beginTransaction();

      try {
        const [userCheck] = await connection.execute(
          'SELECT id FROM users WHERE id = ?',
          [userId]
        );
        if (userCheck.length === 0) throw new Error('User not found');

        const [accountCheck] = await connection.execute(`
          SELECT id, balance FROM user_currency_accounts 
          WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
        `, [userId, currencyCode]);

        let currentBalance = 0;
        let accountCreated = false;

        if (accountCheck.length === 0) {
          const [inactiveCheck] = await connection.execute(
            'SELECT id FROM user_currency_accounts WHERE user_id = ? AND currency_code = ?',
            [userId, currencyCode]
          );

          if (inactiveCheck.length > 0) {
            await connection.execute(`
              UPDATE user_currency_accounts 
              SET is_active = TRUE, balance = 0, updated_at = NOW()
              WHERE user_id = ? AND currency_code = ?
            `, [userId, currencyCode]);
          } else {
            await connection.execute(`
              INSERT INTO user_currency_accounts 
              (user_id, currency_code, balance, is_default, is_active) 
              VALUES (?, ?, 0, FALSE, TRUE)
            `, [userId, currencyCode]);
          }
          accountCreated = true;
        } else {
          currentBalance = parseFloat(accountCheck[0].balance);
        }

        const newBalance = currentBalance + parseFloat(amount);

        await connection.execute(`
          UPDATE user_currency_accounts 
          SET balance = ?, updated_at = NOW() 
          WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
        `, [newBalance, userId, currencyCode]);

        await connection.execute(`
          INSERT INTO user_transactions 
            (user_id, currency_code, transaction_type, amount, balance_before, balance_after, description) 
          VALUES (?, ?, ?, ?, ?, ?, ?)
        `, [
          userId,
          currencyCode,
          transaction_type,
          parseFloat(amount),
          currentBalance,
          newBalance,
          description || 'Manual deposit'
        ]);

        await connection.commit();

        res.json({
          success: true,
          message: accountCreated
            ? 'Currency account created and money added successfully'
            : 'Money added successfully',
          data: {
            user_id: parseInt(userId),
            currency_code: currencyCode,
            amount_added: parseFloat(amount),
            balance_before: currentBalance,
            balance_after: newBalance,
            transaction_type,
            account_created: accountCreated
          }
        });

      } catch (err) {
        await connection.rollback();
        throw err;
      } finally {
        connection.release();
      }

    } catch (error) {
      console.error('Error adding money:', error);
      res.status(500).json({
        success: false,
        error: error.message || 'Failed to add money to account'
      });
    }
  });

  // ─── DELETE close currency account ────────────────────────────────────────
  app.delete('/api/users/:userId/currencies/:currencyCode', async (req, res) => {
    try {
      const { userId, currencyCode } = req.params;

      const [userCheck] = await pool.execute(
        'SELECT id FROM users WHERE id = ?',
        [userId]
      );
      if (userCheck.length === 0) {
        return res.status(404).json({ success: false, error: 'User not found' });
      }

      const [accountCheck] = await pool.execute(`
        SELECT id, balance, is_default FROM user_currency_accounts 
        WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
      `, [userId, currencyCode]);

      if (accountCheck.length === 0) {
        return res.status(404).json({ success: false, error: 'Currency account not found' });
      }

      const balance = parseFloat(accountCheck[0].balance);
      const isDefault = accountCheck[0].is_default;

      if (balance > 0.001) {
        return res.status(400).json({
          success: false,
          error: 'Cannot close account with remaining balance. Please convert or transfer your funds first.',
          data: { current_balance: balance, currency_code: currencyCode }
        });
      }

      await pool.execute(`
        UPDATE user_currency_accounts 
        SET is_active = FALSE, updated_at = NOW() 
        WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
      `, [userId, currencyCode]);

      if (isDefault) {
        const [otherAccounts] = await pool.execute(`
          SELECT currency_code FROM user_currency_accounts 
          WHERE user_id = ? AND is_active = TRUE 
          ORDER BY created_at ASC LIMIT 1
        `, [userId]);

        if (otherAccounts.length > 0) {
          await pool.execute(`
            UPDATE user_currency_accounts 
            SET is_default = TRUE 
            WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
          `, [userId, otherAccounts[0].currency_code]);
        }
      }

      res.json({
        success: true,
        message: 'Currency account closed successfully',
        data: {
          user_id: parseInt(userId),
          currency_code: currencyCode,
          final_balance: balance
        }
      });

    } catch (error) {
      console.error('Error closing currency account:', error);
      res.status(500).json({ success: false, error: 'Failed to close currency account' });
    }
  });

  // ─── GET transactions ──────────────────────────────────────────────────────
  app.get('/api/users/:userId/transactions', async (req, res) => {
    try {
      const { userId } = req.params;
      const currency_code = req.query.currency_code;
      const limit = Math.max(1, parseInt(req.query.limit) || 50);
      const offset = Math.max(0, parseInt(req.query.offset) || 0);
  
      const [userCheck] = await pool.execute(
        'SELECT id FROM users WHERE id = ?',
        [userId]
      );
      if (userCheck.length === 0) {
        return res.status(404).json({ success: false, error: 'User not found' });
      }
  
      let query = `
        SELECT 
          ut.id,
          ut.currency_code,
          ut.transaction_type,
          ut.amount,
          ut.fee_amount,
          ut.balance_before,
          ut.balance_after,
          ut.description,
          ut.reference_id,
          ut.created_at,
          tr.amount           AS transfer_send_amount,
          tr.exchange_rate,
          tr.converted_amount,
          tr.converted_currency,
          tr.currency_code    AS send_currency,
          tr.transfer_fee
        FROM user_transactions ut
        LEFT JOIN user_transfers tr ON ut.reference_id = tr.reference_id
        WHERE ut.user_id = ?
      `;
      const queryParams = [userId];
  
      if (currency_code) {
        query += ' AND ut.currency_code = ?';
        queryParams.push(currency_code);
      }
  
      query += ` ORDER BY ut.created_at DESC LIMIT ${limit} OFFSET ${offset}`;
  
      const [transactions] = await pool.execute(query, queryParams);
  
      return res.json({
        success: true,
        data: {
          user_id: parseInt(userId),
          transactions: transactions.map(tx => ({
            id: tx.id,
            currency_code: tx.currency_code,
            transaction_type: tx.transaction_type,
            amount: parseFloat(tx.amount),
            fee_amount: tx.fee_amount != null ? parseFloat(tx.fee_amount) : null,
            balance_before: parseFloat(tx.balance_before),
            balance_after: parseFloat(tx.balance_after),
            description: tx.description || '',
            reference_id: tx.reference_id || '',
            created_at: tx.created_at,
            transfer_send_amount: tx.transfer_send_amount != null
              ? parseFloat(tx.transfer_send_amount) : null,
            exchange_rate: tx.exchange_rate != null
              ? parseFloat(tx.exchange_rate) : null,
            converted_amount: tx.converted_amount != null
              ? parseFloat(tx.converted_amount) : null,
            converted_currency: tx.converted_currency || null,
            send_currency: tx.send_currency || null,
            transfer_fee: tx.transfer_fee != null
              ? parseFloat(tx.transfer_fee) : null,
          })),
          pagination: {
            limit,
            offset,
            total_returned: transactions.length
          }
        }
      });
  
    } catch (error) {
      console.error('❌ GET transactions error:', error.message);
      return res.status(500).json({
        success: false,
        error: 'Failed to get transaction history',
        detail: error.message
      });
    }
  });

  // ─── GET total balance ─────────────────────────────────────────────────────
  app.get('/api/users/:userId/total-balance', async (req, res) => {
    try {
      const { userId } = req.params;

      const [userCheck] = await pool.execute(
        'SELECT id, country FROM users WHERE id = ?',
        [userId]
      );
      if (userCheck.length === 0) {
        return res.status(404).json({ success: false, error: 'User not found' });
      }

      const [defaultCurrency] = await pool.execute(`
        SELECT currency_code FROM user_currency_accounts 
        WHERE user_id = ? AND is_default = TRUE AND is_active = TRUE LIMIT 1
      `, [userId]);

      const baseCurrency = defaultCurrency.length > 0
        ? defaultCurrency[0].currency_code
        : 'USD';

      const [accounts] = await pool.execute(`
        SELECT currency_code, balance FROM user_currency_accounts 
        WHERE user_id = ? AND is_active = TRUE
      `, [userId]);

      res.json({
        success: true,
        data: {
          user_id: parseInt(userId),
          base_currency: baseCurrency,
          currency_balances: accounts.map(a => ({
            currency_code: a.currency_code,
            balance: parseFloat(a.balance)
          })),
          total_accounts: accounts.length
        }
      });

    } catch (error) {
      console.error('Error getting total balance:', error);
      res.status(500).json({ success: false, error: 'Failed to get total balance' });
    }
  });

}

module.exports = { setupUserCurrencyRoutes };