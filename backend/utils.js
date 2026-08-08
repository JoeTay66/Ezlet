const crypto = require('crypto');

// Utility functions
function maskEmail(email) {
  if (!email || !email.includes('@')) {
    return 'unknown@example.com';
  }

  try {
    const [username, domain] = email.split('@');
    
    let maskedUsername;
    if (username.length <= 2) {
      maskedUsername = username[0] + '*'.repeat(username.length - 1);
    } else {
      maskedUsername = username.substring(0, 2) + '*'.repeat(username.length - 3) + username.slice(-1);
    }

    let maskedDomain = domain;
    if (domain.includes('.')) {
      const domainParts = domain.split('.');
      const domainName = domainParts[0];
      const domainExt = domainParts[domainParts.length - 1];
      
      if (domainName.length <= 2) {
        maskedDomain = domainName[0] + '*'.repeat(domainName.length - 1) + '.' + domainExt;
      } else {
        maskedDomain = domainName[0] + '*'.repeat(domainName.length - 2) + domainName.slice(-1) + '.' + domainExt;
      }
    }

    return `${maskedUsername}@${maskedDomain}`;
  } catch (error) {
    return 'unknown@example.com';
  }
}

async function sendVerificationEmail(emailTransporter, email, token, PORT) {
  try {
    const verificationUrl = `https://64c9-2405-3800-837-99bc-45f2-2c7d-4269-81d2.ngrok-free.app/api/verify-email/${token}`;
    const emailTemplate = `
      <!DOCTYPE html>
      <html>
      <head>
          <style>
              body { font-family: Arial, sans-serif; margin: 0; padding: 20px; background-color: #f5f5f5; }
              .container { max-width: 600px; margin: 0 auto; background-color: white; border-radius: 10px; padding: 30px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); }
              .header { text-align: center; margin-bottom: 30px; }
              .logo { font-size: 24px; font-weight: bold; color: #FF6B9D; margin-bottom: 10px; }
              .title { font-size: 28px; font-weight: bold; color: #333; margin-bottom: 20px; }
              .content { color: #666; line-height: 1.6; margin-bottom: 30px; }
              .verify-btn { display: inline-block; background: linear-gradient(135deg, #FF6B9D, #FF8E9B); color: white; padding: 15px 30px; text-decoration: none; border-radius: 25px; font-weight: bold; margin: 20px 0; }
              .footer { text-align: center; color: #999; font-size: 14px; margin-top: 30px; }
              .warning { background-color: #fff3cd; border: 1px solid #ffeaa7; color: #856404; padding: 15px; border-radius: 5px; margin: 20px 0; }
          </style>
      </head>
      <body>
          <div class="container">
              <div class="header">
                  <div class="logo">Ezlet</div>
                  <h1 class="title">Verify Your Email</h1>
              </div>
              
              <div class="content">
                  <p>Hello,</p>
                  <p>To continue opening your account, confirm your email address</p>
                  <p>Confirm that we've got the right email address for you. This makes sure you'll receive important emails about your account.</p>
                  <div style="text-align: center;">
                      <a href="${verificationUrl}" class="verify-btn">Confirm email address</a>
                  </div>
                  
                  <p>Thanks,</p>
                  <p>The Ec Team</p>

                  <div class="warning">
                      <strong>⚠️ Important:</strong> This verification link will expire in 15 minutes for security reasons.
                  </div>
                  
                  <p>If the button doesn't work, you can copy and paste this link into your browser:</p>
                  <p style="word-break: break-all; color: #007bff;">${verificationUrl}</p>
                  
                  <p>If you didn't create an account with us, please ignore this email.</p>
              </div>
              
              <div class="footer">
                  <p>© 2025 Ec-Wallet. All rights reserved.</p>
                  <p>This is an automated email, please do not reply.</p>
              </div>
          </div>
      </body>
      </html>
    `;

    const mailOptions = {
      from: process.env.EMAIL_USER || 'ececwallet@gmail.com',
      to: email,
      subject: 'Please Confirm Your E-mail',
      html: emailTemplate
    };

    await emailTransporter.sendMail(mailOptions);
    return true;
  } catch (error) {
    console.error('Failed to send email:', error);
    return false;
  }
}

// Helper function: Send password reset email
async function sendPasswordResetEmail(emailTransporter, email, username, token, PORT) {
  try {
    const resetUrl = `https://64c9-2405-3800-837-99bc-45f2-2c7d-4269-81d2.ngrok-free.app/reset-password/${token}`;
    
    const emailTemplate = `
      <!DOCTYPE html>
      <html>
      <head>
          <style>
              body { font-family: Arial, sans-serif; margin: 0; padding: 20px; background-color: #f5f5f5; }
              .container { max-width: 600px; margin: 0 auto; background-color: white; border-radius: 10px; padding: 30px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); }
              .header { text-align: center; margin-bottom: 30px; }
              .logo { font-size: 24px; font-weight: bold; color: #FF6B9D; margin-bottom: 10px; }
              .title { font-size: 28px; font-weight: bold; color: #333; margin-bottom: 20px; }
              .content { color: #666; line-height: 1.6; margin-bottom: 30px; }
              .reset-btn { display: inline-block; background: linear-gradient(135deg, #FF6B9D, #FF8E9B); color: white; padding: 15px 30px; text-decoration: none; border-radius: 25px; font-weight: bold; margin: 20px 0; }
              .footer { text-align: center; color: #999; font-size: 14px; margin-top: 30px; }
              .warning { background-color: #fff3cd; border: 1px solid #ffeaa7; color: #856404; padding: 15px; border-radius: 5px; margin: 20px 0; }
              .security-note { background-color: #f8f9fa; border-left: 4px solid #007bff; padding: 15px; margin: 20px 0; }
          </style>
      </head>
      <body>
          <div class="container">
              <div class="header">
                  <div class="logo">Ezlet</div>
                  <h1 class="title">Reset Your Password</h1>
              </div>
              
              <div class="content">
                  <p>Hello ${username},</p>
                  <p>We received a request to reset your password for your Ezlet account.</p>
                  <p>Click the button below to create a new password:</p>
                  
                  <div style="text-align: center;">
                      <a href="${resetUrl}" class="reset-btn">Reset My Password</a>
                  </div>
                  
                  <div class="warning">
                      <strong>⚠️ Important:</strong> This password reset link will expire in 15 minutes for security reasons.
                  </div>
                  
                  <div class="security-note">
                      <strong>🔒 Security Note:</strong><br>
                      • If you didn't request this password reset, please ignore this email<br>
                      • Never share this link with anyone<br>
                      • This link can only be used once
                  </div>
                  
                  <p>If the button doesn't work, you can copy and paste this link into your browser:</p>
                  <p style="word-break: break-all; color: #007bff;">${resetUrl}</p>
                  
                  <p>Thanks,<br>The Ezlet Team</p>
              </div>
              
              <div class="footer">
                  <p>© 2025 Ezlet. All rights reserved.</p>
                  <p>This is an automated email, please do not reply.</p>
              </div>
          </div>
      </body>
      </html>
    `;

    const mailOptions = {
      from: process.env.EMAIL_USER || 'ececwallet@gmail.com',
      to: email,
      subject: 'Reset Your Ezlet Password',
      html: emailTemplate
    };

    await emailTransporter.sendMail(mailOptions);
    return true;
  } catch (error) {
    console.error('Failed to send password reset email:', error);
    return false;
  }
}

// Helper function: Send password reset confirmation email
async function sendPasswordResetConfirmationEmail(emailTransporter, email, username) {
  try {
    const emailTemplate = `
      <!DOCTYPE html>
      <html>
      <head>
          <style>
              body { font-family: Arial, sans-serif; margin: 0; padding: 20px; background-color: #f5f5f5; }
              .container { max-width: 600px; margin: 0 auto; background-color: white; border-radius: 10px; padding: 30px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); }
              .header { text-align: center; margin-bottom: 30px; }
              .logo { font-size: 24px; font-weight: bold; color: #FF6B9D; margin-bottom: 10px; }
              .title { font-size: 28px; font-weight: bold; color: #27ae60; margin-bottom: 20px; }
              .content { color: #666; line-height: 1.6; margin-bottom: 30px; }
              .footer { text-align: center; color: #999; font-size: 14px; margin-top: 30px; }
              .success-box { background-color: #d4edda; border: 1px solid #c3e6cb; color: #155724; padding: 15px; border-radius: 5px; margin: 20px 0; text-align: center; }
          </style>
      </head>
      <body>
          <div class="container">
              <div class="header">
                  <div class="logo">Ezlet</div>
                  <h1 class="title">✅ Password Reset Successful</h1>
              </div>
              
              <div class="content">
                  <p>Hello ${username},</p>
                  
                  <div class="success-box">
                      <strong>Your password has been successfully reset!</strong>
                  </div>
                  
                  <p>Your Ezlet account password was changed at ${new Date().toLocaleString()}.</p>
                  
                  <p><strong>What's next?</strong></p>
                  <ul>
                      <li>You can now log in to your account with your new password</li>
                      <li>Make sure to keep your new password secure</li>
                      <li>Consider enabling two-factor authentication if available</li>
                  </ul>
                  
                  <p><strong>If you didn't make this change:</strong></p>
                  <p>If you didn't reset your password, please contact our support team immediately and change your password again.</p>
                  
                  <p>Thanks,<br>The Ezlet Team</p>
              </div>
              
              <div class="footer">
                  <p>© 2025 Ezlet. All rights reserved.</p>
                  <p>This is an automated email, please do not reply.</p>
              </div>
          </div>
      </body>
      </html>
    `;

    const mailOptions = {
      from: process.env.EMAIL_USER || 'ececwallet@gmail.com',
      to: email,
      subject: 'Your Ezlet Password Has Been Reset',
      html: emailTemplate
    };

    await emailTransporter.sendMail(mailOptions);
    return true;
  } catch (error) {
    console.error('Failed to send confirmation email:', error);
    return false;
  }
}

module.exports = {
  maskEmail,
  sendVerificationEmail,
  sendPasswordResetEmail,
  sendPasswordResetConfirmationEmail
};