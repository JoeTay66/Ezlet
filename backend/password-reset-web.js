// password-reset-web.js - Part 6: 密码重置网页界面
const { maskEmail } = require('./utils');

function setupPasswordResetWeb(app, pool) {

// 4. Password Reset Web Interface (for clicking links from email)
app.get('/reset-password/:token', async (req, res) => {
  try {
    const { token } = req.params;

    // Verify token first
    const [tokens] = await pool.execute(
      `SELECT prt.*, u.username, u.email 
       FROM password_reset_tokens prt 
       JOIN users u ON prt.user_id = u.id 
       WHERE prt.token = ? AND prt.is_used = FALSE`,
      [token]
    );

    let pageContent = '';
    
    if (tokens.length === 0) {
      // Invalid token page
      pageContent = `
        <!DOCTYPE html>
        <html>
        <head>
            <title>Invalid Reset Link</title>
            <meta charset="UTF-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0">
            <style>
                ${getPasswordResetPageStyles()}
            </style>
        </head>
        <body>
            <div class="container">
                <div class="card error-card">
                    <div class="icon error-icon">❌</div>
                    <h1>Invalid Reset Link</h1>
                    <p>This password reset link is invalid or has already been used.</p>
                    <p>Please request a new password reset from the app.</p>
                    <button onclick="window.close()" class="btn btn-secondary">Close Window</button>
                </div>
            </div>
        </body>
        </html>
      `;
    } else {
      const resetToken = tokens[0];
      
      // Check if expired
      if (new Date() > new Date(resetToken.expires_at)) {
        pageContent = `
          <!DOCTYPE html>
          <html>
          <head>
              <title>Reset Link Expired</title>
              <meta charset="UTF-8">
              <meta name="viewport" content="width=device-width, initial-scale=1.0">
              <style>
                  ${getPasswordResetPageStyles()}
              </style>
          </head>
          <body>
              <div class="container">
                  <div class="card error-card">
                      <div class="icon warning-icon">⏰</div>
                      <h1>Reset Link Expired</h1>
                      <p>This password reset link has expired.</p>
                      <p>Please request a new password reset from the app.</p>
                      <button onclick="window.close()" class="btn btn-secondary">Close Window</button>
                  </div>
              </div>
          </body>
          </html>
        `;
      } else {
        // Valid token - show reset form
        pageContent = `
          <!DOCTYPE html>
          <html>
          <head>
              <title>Reset Your Password</title>
              <meta charset="UTF-8">
              <meta name="viewport" content="width=device-width, initial-scale=1.0">
              <style>
                  ${getPasswordResetPageStyles()}
              </style>
          </head>
          <body>
              <div class="container">
                  <div class="card">
                      <div class="icon">🔐</div>
                      <h1>Reset Your Password</h1>
                      <p class="email">for ${maskEmail(resetToken.email)}</p>
                      
                      <form id="resetForm">
                          <div class="form-group">
                              <label for="newPassword">New Password</label>
                              <input type="password" id="newPassword" name="newPassword" required minlength="8">
                              <small>Password must be at least 8 characters long</small>
                          </div>
                          
                          <div class="form-group">
                              <label for="confirmPassword">Confirm Password</label>
                              <input type="password" id="confirmPassword" name="confirmPassword" required minlength="8">
                          </div>
                          
                          <button type="submit" class="btn btn-primary" id="submitBtn">
                              <span id="btnText">Reset Password</span>
                              <span id="btnLoading" style="display:none;">Resetting...</span>
                          </button>
                      </form>
                      
                      <div id="message" class="message" style="display:none;"></div>
                  </div>
              </div>
              
              <script>
                  ${getPasswordResetPageScript(token)}
              </script>
          </body>
          </html>
        `;
      }
    }

    res.send(pageContent);
    
  } catch (error) {
    console.error('Password reset page error:', error);
    res.status(500).send('<h1>Internal Server Error</h1>');
  }
});

}

// Helper function: Password reset page styles
function getPasswordResetPageStyles() {
  return `
    * { margin: 0; padding: 0; box-sizing: border-box; }
    body { 
        font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; 
        background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); 
        min-height: 100vh; 
        display: flex; 
        align-items: center; 
        justify-content: center;
        padding: 20px;
    }
    .container { width: 100%; max-width: 400px; }
    .card { 
        background: white; 
        border-radius: 20px; 
        padding: 40px 30px; 
        box-shadow: 0 20px 40px rgba(0,0,0,0.1); 
        text-align: center;
    }
    .error-card { border: 2px solid #e74c3c; }
    .icon { 
        font-size: 48px; 
        margin-bottom: 20px; 
    }
    .error-icon { color: #e74c3c; }
    .warning-icon { color: #f39c12; }
    h1 { 
        color: #333; 
        margin-bottom: 10px; 
        font-size: 24px;
    }
    .email { 
        color: #666; 
        margin-bottom: 30px; 
        font-size: 14px;
    }
    .form-group { 
        margin-bottom: 20px; 
        text-align: left;
    }
    label { 
        display: block; 
        margin-bottom: 8px; 
        color: #333; 
        font-weight: 600;
    }
    input[type="password"] { 
        width: 100%; 
        padding: 12px 16px; 
        border: 2px solid #e1e1e1; 
        border-radius: 10px; 
        font-size: 16px; 
        transition: border-color 0.3s;
    }
    input[type="password"]:focus { 
        outline: none; 
        border-color: #FF6B9D;
    }
    small { 
        color: #666; 
        font-size: 12px;
    }
    .btn { 
        padding: 12px 30px; 
        border: none; 
        border-radius: 25px; 
        font-size: 16px; 
        font-weight: bold; 
        cursor: pointer; 
        transition: all 0.3s;
        margin: 10px 5px;
    }
    .btn-primary { 
        background: linear-gradient(135deg, #FF6B9D, #FF8E9B); 
        color: white; 
        width: 100%;
    }
    .btn-primary:hover { 
        transform: translateY(-2px); 
        box-shadow: 0 10px 20px rgba(255, 107, 157, 0.3);
    }
    .btn-primary:disabled { 
        opacity: 0.6; 
        cursor: not-allowed; 
        transform: none;
    }
    .btn-secondary { 
        background: #6c757d; 
        color: white;
    }
    .btn-secondary:hover { 
        background: #5a6268;
    }
    .message { 
        margin-top: 20px; 
        padding: 12px; 
        border-radius: 8px; 
        font-weight: 500;
    }
    .message.success { 
        background: #d4edda; 
        color: #155724; 
        border: 1px solid #c3e6cb;
    }
    .message.error { 
        background: #f8d7da; 
        color: #721c24; 
        border: 1px solid #f5c6cb;
    }
  `;
}

// Helper function: Password reset page JavaScript
function getPasswordResetPageScript(token) {
  return `
    document.getElementById('resetForm').addEventListener('submit', async function(e) {
        e.preventDefault();
        
        const submitBtn = document.getElementById('submitBtn');
        const btnText = document.getElementById('btnText');
        const btnLoading = document.getElementById('btnLoading');
        const messageDiv = document.getElementById('message');
        
        const newPassword = document.getElementById('newPassword').value;
        const confirmPassword = document.getElementById('confirmPassword').value;
        
        // Basic validation
        if (newPassword.length < 8) {
            showMessage('Password must be at least 8 characters long', 'error');
            return;
        }
        
        if (newPassword !== confirmPassword) {
            showMessage('Passwords do not match', 'error');
            return;
        }
        
        // Show loading state
        submitBtn.disabled = true;
        btnText.style.display = 'none';
        btnLoading.style.display = 'inline';
        
        try {
            const response = await fetch('/api/reset-password', {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify({
                    token: '${token}',
                    newPassword: newPassword,
                    confirmPassword: confirmPassword
                })
            });
            
            const data = await response.json();
            
            if (data.success) {
                showMessage('Password reset successfully! You can now log in with your new password.', 'success');
                document.getElementById('resetForm').style.display = 'none';
                
                // Try to communicate with the app
                if (window.opener) {
                    window.opener.postMessage({
                        type: 'PASSWORD_RESET_SUCCESS',
                        message: 'Password reset successfully'
                    }, '*');
                }
                
                setTimeout(() => {
                    window.close();
                }, 3000);
            } else {
                showMessage(data.error || 'Failed to reset password', 'error');
            }
        } catch (error) {
            console.error('Reset password error:', error);
            showMessage('Network error. Please try again.', 'error');
        } finally {
            // Reset button state
            submitBtn.disabled = false;
            btnText.style.display = 'inline';
            btnLoading.style.display = 'none';
        }
    });
    
    function showMessage(text, type) {
        const messageDiv = document.getElementById('message');
        messageDiv.textContent = text;
        messageDiv.className = 'message ' + type;
        messageDiv.style.display = 'block';
    }
    
    // Password strength indicator
    document.getElementById('newPassword').addEventListener('input', function(e) {
        const password = e.target.value;
        // You can add password strength indicator here if needed
    });
  `;
}

module.exports = { setupPasswordResetWeb };