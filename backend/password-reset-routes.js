// password-reset-routes.js - Part 5: 密码重置相关路由
const bcrypt = require('bcrypt');
const crypto = require('crypto');
const { maskEmail, sendPasswordResetEmail, sendPasswordResetConfirmationEmail } = require('./utils');

function setupPasswordResetRoutes(app, pool, emailTransporter, PORT) {

// 1. Request Password Reset - Send reset email
app.post('/api/request-password-reset', async (req, res) => {
  try {
    const { email } = req.body;

    if (!email) {
      return res.status(400).json({ error: 'Email is required' });
    }



    // Check if user exists
    const [users] = await pool.execute(
      'SELECT id, username, email FROM users WHERE email = ? AND is_active = TRUE',
      [email.toLowerCase().trim()]
    );

    // Always return success message for security (don't reveal if email exists)
    if (users.length === 0) {
      return res.json({
        success: true,
        message: 'If an account with this email exists, you will receive a password reset link.',
        email: maskEmail(email)
      });
    }

    const user = users[0];

    // Generate reset token
    const resetToken = crypto.randomBytes(32).toString('hex');
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000); // 15 minutes

    // Store reset token in database
    await pool.execute(
      `INSERT INTO password_reset_tokens (user_id, email, token, expires_at) 
       VALUES (?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE 
       token = VALUES(token), 
       expires_at = VALUES(expires_at), 
       is_used = FALSE, 
       created_at = NOW()`,
      [user.id, user.email, resetToken, expiresAt]
    );

    // Send reset email
    const emailSent = await sendPasswordResetEmail(emailTransporter, user.email, user.username, resetToken, PORT);
    
    if (emailSent) {
      res.json({
        success: true,
        message: 'Password reset link has been sent to your email address.',
        email: maskEmail(user.email)
      });
    } else {
      res.status(500).json({ 
        error: 'Failed to send reset email. Please try again later.' 
      });
    }

  } catch (error) {
    console.error('Request password reset error:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

// 2. Verify Reset Token
app.get('/api/verify-reset-token/:token', async (req, res) => {
  try {
    const { token } = req.params;

    if (!token) {
      return res.status(400).json({ error: 'Reset token is required' });
    }

    // Find the token
    const [tokens] = await pool.execute(
      `SELECT prt.*, u.username, u.email 
       FROM password_reset_tokens prt 
       JOIN users u ON prt.user_id = u.id 
       WHERE prt.token = ? AND prt.is_used = FALSE`,
      [token]
    );

    if (tokens.length === 0) {
      return res.status(400).json({
        error: 'Invalid or expired reset token',
        expired: true
      });
    }

    const resetToken = tokens[0];

    // Check if token is expired
    if (new Date() > new Date(resetToken.expires_at)) {
      return res.status(400).json({
        error: 'Reset token has expired',
        expired: true
      });
    }

    // Token is valid
    res.json({
      success: true,
      message: 'Reset token is valid',
      email: maskEmail(resetToken.email),
      username: resetToken.username
    });

  } catch (error) {
    console.error('Verify reset token error:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

// 3. Reset Password with Token
app.post('/api/reset-password', async (req, res) => {
  try {
    const { token, newPassword, confirmPassword } = req.body;

    if (!token || !newPassword || !confirmPassword) {
      return res.status(400).json({ 
        error: 'Token, new password, and confirm password are required' 
      });
    }

    // Validate password match
    if (newPassword !== confirmPassword) {
      return res.status(400).json({ 
        error: 'Passwords do not match' 
      });
    }

    // Validate password strength
    if (newPassword.length < 8) {
      return res.status(400).json({ 
        error: 'Password must be at least 8 characters long' 
      });
    }

    // Find the token
    const [tokens] = await pool.execute(
      `SELECT prt.*, u.id as user_id, u.username, u.email 
       FROM password_reset_tokens prt 
       JOIN users u ON prt.user_id = u.id 
       WHERE prt.token = ? AND prt.is_used = FALSE`,
      [token]
    );

    if (tokens.length === 0) {
      return res.status(400).json({
        error: 'Invalid or already used reset token'
      });
    }

    const resetToken = tokens[0];

    // Check if token is expired
    if (new Date() > new Date(resetToken.expires_at)) {
      return res.status(400).json({
        error: 'Reset token has expired'
      });
    }

    // Hash new password
    const saltRounds = 10;
    const newPasswordHash = await bcrypt.hash(newPassword, saltRounds);

    // Update user password
    await pool.execute(
      'UPDATE users SET password_hash = ?, updated_at = NOW() WHERE id = ?',
      [newPasswordHash, resetToken.user_id]
    );

    // Mark token as used
    await pool.execute(
      'UPDATE password_reset_tokens SET is_used = TRUE WHERE token = ?',
      [token]
    );

    // Send confirmation email
    await sendPasswordResetConfirmationEmail(emailTransporter, resetToken.email, resetToken.username);

    res.json({
      success: true,
      message: 'Password has been reset successfully',
      user: {
        id: resetToken.user_id,
        username: resetToken.username,
        email: resetToken.email
      }
    });

  } catch (error) {
    console.error('Reset password error:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

}

module.exports = { setupPasswordResetRoutes };