// user-routes.js - Part 4: 用户管理路由
const bcrypt = require('bcrypt');
const { maskEmail } = require('./utils');

function setupUserRoutes(app, pool) {

  // Check phone availability
  app.post('/api/check-phone-availability', async (req, res) => {
    try {
      const { phone_number } = req.body;

      if (!phone_number) {
        return res.status(400).json({ error: 'Phone number is required' });
      }

      // Check if phone number already exists
      const [existingUsers] = await pool.execute(
        'SELECT email FROM users WHERE phone_number = ?',
        [phone_number]
      );

      if (existingUsers.length > 0) {
        const maskedEmail = maskEmail(existingUsers[0].email);
        res.status(409).json({
          available: false,
          message: 'Phone number already in use',
          connected_email: maskedEmail
        });
      } else {
        res.json({
          available: true,
          message: 'Phone number is available'
        });
      }
    } catch (error) {
      console.error('Check phone availability error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // Check user data availability
  app.post('/api/check-user-data-availability', async (req, res) => {
    try {
      const { email, phone_number, username } = req.body;
      let hasConflicts = false;
      const details = {};

      // Check email
      if (email) {
        const [emailResults] = await pool.execute('SELECT id FROM users WHERE email = ?', [email]);
        details.email = {
          available: emailResults.length === 0,
          message: emailResults.length === 0 ? 'Email is available' : 'Email is already in use'
        };
        if (emailResults.length > 0) hasConflicts = true;
      }

      // Check phone
      if (phone_number) {
        const [phoneResults] = await pool.execute('SELECT id FROM users WHERE phone_number = ?', [phone_number]);
        details.phone = {
          available: phoneResults.length === 0,
          message: phoneResults.length === 0 ? 'Phone number is available' : 'Phone number is already in use'
        };
        if (phoneResults.length > 0) hasConflicts = true;
      }

      // Check username
      if (username) {
        const [usernameResults] = await pool.execute('SELECT id FROM users WHERE username = ?', [username]);
        details.username = {
          available: usernameResults.length === 0,
          message: usernameResults.length === 0 ? 'Username is available' : 'Username is already in use'
        };
        if (usernameResults.length > 0) hasConflicts = true;
      }

      res.json({
        has_conflicts: hasConflicts,
        details: details
      });
    } catch (error) {
      console.error('Check user data availability error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // Create user
  app.post('/api/users', async (req, res) => {
    try {
      const { username, email, phone_number, country, password, pin } = req.body;

      // Check required fields
      const requiredFields = ['username', 'email', 'phone_number', 'country', 'password'];
      for (const field of requiredFields) {
        if (!req.body[field]) {
          return res.status(400).json({ error: `${field} is required` });
        }
      }

      // Check if email has been verified
      const [verifiedTokens] = await pool.execute(
        'SELECT * FROM email_verification_tokens WHERE email = ? AND is_used = TRUE AND expires_at > NOW()',
        [email]
      );

      if (verifiedTokens.length === 0) {
        return res.status(400).json({ error: 'Email must be verified before registration' });
      }

      // Check if username already exists
      const [usernameCheck] = await pool.execute('SELECT id FROM users WHERE username = ?', [username]);
      if (usernameCheck.length > 0) {
        return res.status(400).json({ error: 'Username already exists' });
      }

      // Check if email already exists
      const [emailCheck] = await pool.execute('SELECT id FROM users WHERE email = ?', [email]);
      if (emailCheck.length > 0) {
        return res.status(400).json({ error: 'Email already exists' });
      }

      // Hash password
      const saltRounds = 10;
      const password_hash = await bcrypt.hash(password, saltRounds);

      // Hash PIN if provided
      let pin_hash = null;
      if (pin) {
        pin_hash = await bcrypt.hash(pin, saltRounds);
      }

      // Create new user with PIN
      const [result] = await pool.execute(
        'INSERT INTO users (username, email, phone_number, country, password_hash, pin_hash) VALUES (?, ?, ?, ?, ?, ?)',
        [username, email, phone_number, country, password_hash, pin_hash]
      );

      // Mark verification token as consumed
      await pool.execute(
        'UPDATE email_verification_tokens SET user_data = ? WHERE email = ? AND is_used = TRUE',
        [`user_id:${result.insertId}`, email]
      );

      // Get created user data
      const [users] = await pool.execute('SELECT * FROM users WHERE id = ?', [result.insertId]);
      const user = users[0];

      res.status(201).json({
        message: 'User created successfully',
        user: {
          id: user.id,
          username: user.username,
          email: user.email,
          phone_number: user.phone_number,
          country: user.country,
          created_at: user.created_at,
          is_active: user.is_active,
          email_verified: true,
          has_pin: !!user.pin_hash // Don't return the actual PIN hash
        }
      });
    } catch (error) {
      console.error('Create user error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // Get all users
  app.get('/api/users', async (req, res) => {
    try {
      const [users] = await pool.execute('SELECT id, username, email, phone_number, country, created_at, is_active FROM users');

      const usersWithVerification = users.map(user => ({
        ...user,
        email_verified: true // All users in the system have verified emails
      }));

      res.json({ users: usersWithVerification });
    } catch (error) {
      console.error('Get users error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // Get single user
  app.get('/api/users/:userId', async (req, res) => {
    try {
      const { userId } = req.params;
      const [users] = await pool.execute(
        `SELECT id, username, email, phone_number, country, 
                created_at, is_active, is_verified, verified_at 
         FROM users WHERE id = ?`,
        [userId]
      );

      if (users.length === 0) {
        return res.status(404).json({ error: 'User not found' });
      }

      const user = users[0];
      res.json({
        user: {
          ...user,
          email_verified: true,
          is_verified: user.is_verified === 1 || user.is_verified === true,
        }
      });
    } catch (error) {
      console.error('Get user error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // Update user
  app.put('/api/users/:userId', async (req, res) => {
    try {
      const { userId } = req.params;
      const { username, email, phone_number, country, password } = req.body;

      // Check if user exists
      const [existingUsers] = await pool.execute('SELECT * FROM users WHERE id = ?', [userId]);
      if (existingUsers.length === 0) {
        return res.status(404).json({ error: 'User not found' });
      }

      const updateFields = [];
      const updateValues = [];

      // Check and update username
      if (username) {
        const [usernameCheck] = await pool.execute('SELECT id FROM users WHERE username = ? AND id != ?', [username, userId]);
        if (usernameCheck.length > 0) {
          return res.status(400).json({ error: 'Username already exists' });
        }
        updateFields.push('username = ?');
        updateValues.push(username);
      }

      // Check and update email
      if (email) {
        const [emailCheck] = await pool.execute('SELECT id FROM users WHERE email = ? AND id != ?', [email, userId]);
        if (emailCheck.length > 0) {
          return res.status(400).json({ error: 'Email already exists' });
        }
        updateFields.push('email = ?');
        updateValues.push(email);
      }

      // Update phone number
      if (phone_number) {
        updateFields.push('phone_number = ?');
        updateValues.push(phone_number);
      }

      // Update country
      if (country) {
        updateFields.push('country = ?');
        updateValues.push(country);
      }

      // Update password
      if (password) {
        const password_hash = await bcrypt.hash(password, 10);
        updateFields.push('password_hash = ?');
        updateValues.push(password_hash);
      }

      if (updateFields.length === 0) {
        return res.status(400).json({ error: 'No fields to update' });
      }

      // Add updated_at
      updateFields.push('updated_at = NOW()');
      updateValues.push(userId);

      // Execute update
      await pool.execute(
        `UPDATE users SET ${updateFields.join(', ')} WHERE id = ?`,
        updateValues
      );

      // Get updated user
      const [updatedUsers] = await pool.execute('SELECT id, username, email, phone_number, country, created_at, updated_at, is_active FROM users WHERE id = ?', [userId]);
      const user = updatedUsers[0];

      res.json({
        message: 'User updated successfully',
        user: {
          ...user,
          email_verified: true
        }
      });
    } catch (error) {
      console.error('Update user error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // Delete user
  app.delete('/api/users/:userId', async (req, res) => {
    try {
      const { userId } = req.params;

      // Check if user exists
      const [existingUsers] = await pool.execute('SELECT id FROM users WHERE id = ?', [userId]);
      if (existingUsers.length === 0) {
        return res.status(404).json({ error: 'User not found' });
      }

      // Delete user
      await pool.execute('DELETE FROM users WHERE id = ?', [userId]);

      res.json({ message: 'User deleted successfully' });
    } catch (error) {
      console.error('Delete user error:', error);
      res.status(500).json({ error: error.message });
    }
  });


  // Get user transfer and payment limits per currency
  app.get('/api/users/:userId/limits', async (req, res) => {
    try {
      const { userId } = req.params;

      // 1. Get user's active currencies
      const [accounts] = await pool.execute(
        'SELECT currency_code FROM user_currency_accounts WHERE user_id = ? AND is_active = TRUE',
        [userId]
      );

      if (accounts.length === 0) {
        return res.json({ success: true, data: [] });
      }

      const limitsData = [];

      for (const account of accounts) {
        const currency = account.currency_code;

        // 2. Get or create limits for this currency
        let [limits] = await pool.execute(
          'SELECT * FROM user_currency_limits WHERE user_id = ? AND currency_code = ?',
          [userId, currency]
        );

        if (limits.length === 0) {
          // Set default limits based on currency (Rough estimation)
          switch (currency.toUpperCase()) {
            case 'MYR':
              defPerPayment = 2000;
              defDailyPayment = 5000;
              defPerTransfer = 5000;
              defDailyTransfer = 20000;
              break;

            case 'USD':
            case 'GBP':
              defPerPayment = 500;
              defDailyPayment = 2000;
              defPerTransfer = 1000;
              defDailyTransfer = 5000;
              break;

            case 'SGD':
            case 'AUD':
            case 'CAD':
              defPerPayment = 1000;
              defDailyPayment = 3000;
              defPerTransfer = 2000;
              defDailyTransfer = 10000;
              break;

            case 'HKD':
              defPerPayment = 5000;
              defDailyPayment = 20000;
              defPerTransfer = 10000;
              defDailyTransfer = 50000;
              break;

            case 'JPY':
              defPerPayment = 50000;
              defDailyPayment = 200000;
              defPerTransfer = 40000;
              defDailyTransfer = 200000;
              break;

            case 'THB':
              defPerPayment = 10000;
              defDailyPayment = 50000;
              defPerTransfer = 20000;
              defDailyTransfer = 100000;
              break;

            default:
              defPerPayment = 500;
              defDailyPayment = 2000;
              defPerTransfer = 1000;
              defDailyTransfer = 5000;
              break;
          }

          await pool.execute(
            `INSERT INTO user_currency_limits 
          (user_id, currency_code, per_payment_limit, daily_payment_limit, per_transfer_limit, daily_transfer_limit) 
          VALUES (?, ?, ?, ?, ?, ?)`,
            [userId, currency, defPerPayment, defDailyPayment, defPerTransfer, defDailyTransfer]
          );

          [limits] = await pool.execute(
            'SELECT * FROM user_currency_limits WHERE user_id = ? AND currency_code = ?',
            [userId, currency]
          );
        }

        const currentLimits = limits[0];

        // 3. Calculate today's Transfer usage (e.g., standard P2P transfers)
        // Assuming 'transfer_out' is used for standard transfers
        const [transferUsage] = await pool.execute(`
        SELECT SUM(amount) as total FROM user_transactions 
        WHERE user_id = ? AND currency_code = ? 
          AND transaction_type = 'transfer_out' 
          AND DATE(created_at) = CURDATE()
      `, [userId, currency]);

        // 4. Calculate today's Payment usage (e.g., QR Scan payments)
        // Assuming 'payment' or 'expense' is used for QR/Merchant payments
        // Adjust the IN clause based on your actual transaction_type enums
        const [paymentUsage] = await pool.execute(`
        SELECT SUM(amount) as total FROM user_transactions 
        WHERE user_id = ? AND currency_code = ? 
          AND transaction_type IN ('payment', 'expense') 
          AND DATE(created_at) = CURDATE()
      `, [userId, currency]);

        limitsData.push({
          currency: currency,
          per_payment_limit: parseFloat(currentLimits.per_payment_limit),
          daily_payment_limit: parseFloat(currentLimits.daily_payment_limit),
          used_daily_payment: parseFloat(paymentUsage[0].total || 0),
          per_transfer_limit: parseFloat(currentLimits.per_transfer_limit),
          daily_transfer_limit: parseFloat(currentLimits.daily_transfer_limit),
          used_daily_transfer: parseFloat(transferUsage[0].total || 0),
        });
      }

      res.json({ success: true, data: limitsData });
    } catch (error) {
      console.error('Get transfer limits error:', error);
      res.status(500).json({ success: false, error: error.message });
    }
  });

  app.post('/api/users/:userId/expense', async (req, res) => {
    const { userId } = req.params;
    const { currency_code, amount, description } = req.body;

    if (!currency_code || !amount || amount <= 0) {
      return res.status(400).json({ error: 'currency_code and valid amount required' });
    }

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      const [accounts] = await conn.execute(
        `SELECT balance FROM user_currency_accounts
         WHERE user_id = ? AND currency_code = ? AND is_active = TRUE`,
        [userId, currency_code]
      );

      if (!accounts.length) {
        throw new Error(`No ${currency_code} wallet found`);
      }

      const balanceBefore = parseFloat(accounts[0].balance);
      if (balanceBefore < amount) {
        throw new Error(`Insufficient balance. Available: ${balanceBefore.toFixed(2)} ${currency_code}`);
      }

      // ✅ 加在这里 ── Payment limit 检查
      const [limits] = await conn.execute(
        'SELECT * FROM user_currency_limits WHERE user_id = ? AND currency_code = ?',
        [userId, currency_code]
      );
      if (limits.length > 0) {
        const perPaymentLimit = parseFloat(limits[0].per_payment_limit);
        if (amount > perPaymentLimit) {
          throw new Error(`Exceeds per-payment limit of ${perPaymentLimit.toFixed(2)} ${currency_code}`);
        }

        const [dailyUsage] = await conn.execute(`
          SELECT SUM(amount) as total FROM user_transactions
          WHERE user_id = ? AND currency_code = ?
            AND transaction_type IN ('payment', 'expense')
            AND DATE(created_at) = CURDATE()
        `, [userId, currency_code]);

        const usedToday = parseFloat(dailyUsage[0].total || 0);
        const dailyPaymentLimit = parseFloat(limits[0].daily_payment_limit);
        if ((usedToday + amount) > dailyPaymentLimit) {
          throw new Error(`Daily payment limit of ${dailyPaymentLimit.toFixed(2)} ${currency_code} exceeded`);
        }
      }
      const balanceAfter = balanceBefore - amount;

      await conn.execute(
        `UPDATE user_currency_accounts SET balance = ?, updated_at = NOW()
         WHERE user_id = ? AND currency_code = ?`,
        [balanceAfter, userId, currency_code]
      );

      const refId = `EXP-${Date.now()}-${Math.random().toString(36).substr(2, 6).toUpperCase()}`;

      // created_at = NOW() + 2s so payment always sorts AFTER conversion records
      // (conversion_out = NOW(), conversion_in = NOW() + 1s, payment = NOW() + 2s)
      await conn.execute(
        `INSERT INTO user_transactions
           (user_id, currency_code, transaction_type, amount, fee_amount,
            balance_before, balance_after, description, reference_id, created_at)
         VALUES (?, ?, 'payment', ?, 0, ?, ?, ?, ?, NOW() + INTERVAL 2 SECOND)`,
        [userId, currency_code, amount, balanceBefore, balanceAfter,
          description || 'Merchant Payment', refId]
      );

      await conn.commit();
      res.json({ success: true, reference_id: refId, balance_after: balanceAfter });

    } catch (err) {
      await conn.rollback();
      console.error('Personal expense error:', err.message);
      res.status(400).json({ error: err.message || 'Payment failed' });
    } finally {
      conn.release();
    }
  });

  // Update user limits for a specific currency
  app.put('/api/users/:userId/limits/:currency', async (req, res) => {
    try {
      const { userId, currency } = req.params;
      const {
        per_payment_limit,
        daily_payment_limit,
        per_transfer_limit,
        daily_transfer_limit
      } = req.body;

      await pool.execute(`
      UPDATE user_currency_limits 
      SET per_payment_limit = ?, 
          daily_payment_limit = ?, 
          per_transfer_limit = ?, 
          daily_transfer_limit = ?, 
          updated_at = NOW() 
      WHERE user_id = ? AND currency_code = ?`,
        [per_payment_limit, daily_payment_limit, per_transfer_limit, daily_transfer_limit, userId, currency]
      );

      res.json({ success: true, message: 'Limits updated successfully' });
    } catch (error) {
      console.error('Update transfer limits error:', error);
      res.status(500).json({ success: false, error: error.message });
    }
  });

  // GET user notifications
  app.get('/api/users/:userId/notifications', async (req, res) => {
    const { userId } = req.params;
    try {
      const [notifications] = await pool.query(
        `SELECT * FROM user_notifications
       WHERE user_id = ?
       ORDER BY created_at DESC
       LIMIT 50`,
        [userId]
      );
      res.json({ success: true, notifications });
    } catch (err) {
      console.error('Get user notifications error:', err);
      res.status(500).json({ error: 'Failed to get notifications' });
    }
  });

  // PUT mark user notifications as read
  app.put('/api/users/:userId/notifications/read', async (req, res) => {
    const { userId } = req.params;
    try {
      await pool.query(
        `UPDATE user_notifications SET is_read = 1 WHERE user_id = ?`,
        [userId]
      );
      res.json({ success: true });
    } catch (err) {
      console.error('Mark notifications read error:', err);
      res.status(500).json({ error: 'Failed to mark read' });
    }
  });

}

module.exports = { setupUserRoutes };