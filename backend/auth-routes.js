// auth-routes.js - Part 3: 认证相关路由
const bcrypt = require('bcrypt');
const crypto = require('crypto');
const { maskEmail, sendVerificationEmail } = require('./utils');

function setupAuthRoutes(app, pool, emailTransporter, PORT) {

  // Health check
  app.get('/api/health', (req, res) => {
    res.json({ status: 'healthy', message: 'Backend is running!' });
  });

  // Gmail Email Login - 专用端点
  app.post('/api/login-email', async (req, res) => {
    try {
      const { email, password } = req.body;

      console.log('Login attempt with email:', email);

      if (!email || !password) {
        return res.status(400).json({ error: 'Email and password are required' });
      }

      // 查找用户通过 email
      const [users] = await pool.execute(
        'SELECT * FROM users WHERE email = ?',
        [email.toLowerCase().trim()]
      );

      console.log('Users found:', users.length);

      if (users.length === 0) {
        return res.status(404).json({ error: 'User not found' });
      }

      const user = users[0];

      // 检查密码
      const passwordMatch = await bcrypt.compare(password, user.password_hash);
      if (!passwordMatch) {
        return res.status(401).json({ error: 'Invalid credentials' });
      }

      // 检查账户是否激活
      if (!user.is_active) {
        return res.status(401).json({ error: 'Account is deactivated' });
      }

      console.log('Gmail login successful for user:', user.email);

      // 返回成功响应
      res.json({
        message: 'Login successful',
        user: {
          id: user.id,
          username: user.username,
          email: user.email,
          phone_number: user.phone_number,
          country: user.country,
          created_at: user.created_at,
          is_active: user.is_active,
          email_verified: true,
          has_pin: !!user.pin_hash,
          is_verified: user.is_verified === 1 || user.is_verified === true, 

        }
      });
    } catch (error) {
      console.error('Gmail login error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // User login (原有的用户名登录)
  app.post('/api/login', async (req, res) => {
    try {
      const { username, password } = req.body;

      if (!username || !password) {
        return res.status(400).json({ error: 'Username and password are required' });
      }

      // Find user by username
      const [users] = await pool.execute('SELECT * FROM users WHERE username = ?', [username]);

      if (users.length === 0) {
        return res.status(401).json({ error: 'Invalid username or password' });
      }

      const user = users[0];

      // Check password
      const passwordMatch = await bcrypt.compare(password, user.password_hash);
      if (!passwordMatch) {
        return res.status(401).json({ error: 'Invalid username or password' });
      }

      if (!user.is_active) {
        return res.status(401).json({ error: 'Account is deactivated' });
      }

      res.json({
        message: 'Login successful',
        user: {
          id: user.id,
          username: user.username,
          email: user.email,
          phone_number: user.phone_number,
          country: user.country,
          created_at: user.created_at,
          is_active: user.is_active,
          email_verified: true,
          has_pin: !!user.pin_hash,
          is_verified: user.is_verified === 1 || user.is_verified === true, 

        }
      });
    } catch (error) {
      console.error('Login error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // Send verification email
  app.post('/api/send-verification-email', async (req, res) => {
    try {
      const { email } = req.body;

      if (!email) {
        return res.status(400).json({ error: 'Email is required' });
      }

      // Check if email already exists in users table
      const [existingUsers] = await pool.execute('SELECT id FROM users WHERE email = ?', [email]);
      if (existingUsers.length > 0) {
        return res.status(400).json({ error: 'Email already registered' });
      }

      // Generate verification token
      const token = crypto.randomBytes(32).toString('hex');
      const expiresAt = new Date(Date.now() + 15 * 60 * 1000); // 15 minutes

      // Delete any existing tokens for this email
      await pool.execute('DELETE FROM email_verification_tokens WHERE email = ?', [email]);

      // Create new token
      await pool.execute(
        'INSERT INTO email_verification_tokens (email, token, expires_at) VALUES (?, ?, ?)',
        [email, token, expiresAt]
      );

      // Send email
      const emailSent = await sendVerificationEmail(emailTransporter, email, token, PORT);

      if (emailSent) {
        res.json({
          message: 'Verification email sent successfully',
          email: email
        });
      } else {
        res.status(500).json({ error: 'Failed to send verification email' });
      }
    } catch (error) {
      console.error('Send verification email error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // Verify email endpoint
  app.get('/api/verify-email/:token', async (req, res) => {
    try {
      const { token } = req.params;

      res.setHeader('ngrok-skip-browser-warning', '1');

      // Find the token
      const [tokens] = await pool.execute(
        'SELECT * FROM email_verification_tokens WHERE token = ?',
        [token]
      );

      if (tokens.length === 0) {
        return res.status(400).send(`
          <!DOCTYPE html>
          <html>
          <head>
              <title>Invalid Token</title>
              <style>
                  body { font-family: Arial, sans-serif; text-align: center; padding: 50px; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; }
                  .container { background: white; color: #333; padding: 40px; border-radius: 10px; display: inline-block; box-shadow: 0 10px 30px rgba(0,0,0,0.3); }
                  .error { color: #e74c3c; font-size: 24px; margin-bottom: 20px; }
              </style>
          </head>
          <body>
              <div class="container">
                  <div class="error">❌ Invalid Verification Token</div>
                  <p>This verification link is invalid or has already been used.</p>
                  <p>Please request a new verification email.</p>
              </div>
          </body>
          </html>
        `);
      }

      const verificationToken = tokens[0];

      // Check if token is expired
      if (new Date() > new Date(verificationToken.expires_at)) {
        return res.status(400).send(`
          <!DOCTYPE html>
          <html>
          <head>
              <title>Token Expired</title>
              <style>
                  body { font-family: Arial, sans-serif; text-align: center; padding: 50px; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; }
                  .container { background: white; color: #333; padding: 40px; border-radius: 10px; display: inline-block; box-shadow: 0 10px 30px rgba(0,0,0,0.3); }
                  .error { color: #f39c12; font-size: 24px; margin-bottom: 20px; }
              </style>
          </head>
          <body>
              <div class="container">
                  <div class="error">⏰ Verification Link Expired</div>
                  <p>This verification link has expired.</p>
                  <p>Please request a new verification email from the app.</p>
              </div>
          </body>
          </html>
        `);
      }

      // Check if already used
      if (verificationToken.is_used) {
        return res.status(200).send(`
          <!DOCTYPE html>
          <html>
          <head>
              <title>Already Verified</title>
              <style>
                  body { font-family: Arial, sans-serif; text-align: center; padding: 50px; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; }
                  .container { background: white; color: #333; padding: 40px; border-radius: 10px; display: inline-block; box-shadow: 0 10px 30px rgba(0,0,0,0.3); }
                  .success { color: #27ae60; font-size: 24px; margin-bottom: 20px; }
              </style>
          </head>
          <body>
              <div class="container">
                  <div class="success">✅ Email Already Verified</div>
                  <p>Your email has already been verified.</p>
                  <p>You can now continue with your registration in the app.</p>
              </div>
          </body>
          </html>
        `);
      }

      // Mark token as used
      await pool.execute(
        'UPDATE email_verification_tokens SET is_used = TRUE WHERE token = ?',
        [token]
      );

      // Return success page
      res.send(`
        <!DOCTYPE html>
        <html>
        <head>
            <title>Email Verified</title>
            <style>
                body { font-family: Arial, sans-serif; text-align: center; padding: 50px; background: linear-gradient(135deg, #11998e 0%, #38ef7d 100%); color: white; }
                .container { background: white; color: #333; padding: 40px; border-radius: 10px; display: inline-block; box-shadow: 0 10px 30px rgba(0,0,0,0.3); }
                .success { color: #27ae60; font-size: 28px; margin-bottom: 20px; }
                .email { background: #f8f9fa; padding: 10px; border-radius: 5px; margin: 20px 0; }
                .instructions { background: #e8f5e8; border: 1px solid #c3e6c3; padding: 15px; border-radius: 5px; margin: 20px 0; }
            </style>
        </head>
        <body>
            <div class="container">
                <div class="success">🎉 Email Successfully Verified!</div>
                <div class="email">📧 ${verificationToken.email}</div>
                <div class="instructions">
                    <strong>✅ What's Next?</strong><br>
                    Your email has been verified successfully!<br>
                    Return to the app to continue your registration.
                </div>
                <p>You can now close this window and go back to the app.</p>
            </div>
            
            <script>
                // Try to communicate with the app (if opened from app)
                if (window.opener) {
                    window.opener.postMessage({
                        type: 'EMAIL_VERIFIED',
                        email: '${verificationToken.email}',
                        verified: true
                    }, '*');
                }
                
                // Auto close after 5 seconds
                setTimeout(() => {
                    window.close();
                }, 5000);
            </script>
        </body>
        </html>
      `);
    } catch (error) {
      console.error('Verify email error:', error);
      res.status(500).json({ error: error.message });
    }
  });

  // 更新用户验证状态的接口
  app.post('/api/user/verify', async (req, res) => {
    try {
      const { userId } = req.body;

      // 执行数据库更新
      const [result] = await pool.execute(
        'UPDATE users SET is_verified = 1, verified_at = NOW() WHERE id = ?',
        [userId]
      );

      if (result.affectedRows > 0) {
        res.json({ success: true, message: 'Identity verified and saved.' });
      } else {
        res.status(404).json({ success: false, message: 'User not found.' });
      }
    } catch (error) {
      res.status(500).json({ success: false, error: error.message });
    }
  });
  
  // Check verification status
  app.post('/api/check-verification-status', async (req, res) => {
    try {
      const { email } = req.body;

      if (!email) {
        return res.status(400).json({ error: 'Email is required' });
      }

      // Check if there's a verified token for this email
      const [verifiedTokens] = await pool.execute(
        'SELECT * FROM email_verification_tokens WHERE email = ? AND is_used = TRUE AND expires_at > NOW()',
        [email]
      );

      if (verifiedTokens.length > 0) {
        res.json({
          verified: true,
          message: 'Email has been verified'
        });
      } else {
        res.json({
          verified: false,
          message: 'Email not yet verified'
        });
      }
    } catch (error) {
      console.error('Check verification status error:', error);
      res.status(500).json({ error: error.message });
    }
  });

}

module.exports = { setupAuthRoutes };