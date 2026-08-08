// face-routes.js
// Add this to your server.js: const { setupFaceRoutes } = require('./face-routes');
// Then call: setupFaceRoutes(app, pool);

function setupFaceRoutes(app, pool) {

    // ── Enrol face descriptor ────────────────────────────────────────────────
    // Called during account verification (registration mode).
    // Saves the face landmark descriptor for the user.
    app.post('/api/users/:userId/face-descriptor', async (req, res) => {
      try {
        const { userId } = req.params;
        const { descriptor } = req.body;
  
        // Validate
        if (!descriptor || !Array.isArray(descriptor) || descriptor.length < 10) {
          return res.status(400).json({ error: 'Invalid face descriptor' });
        }
  
        // Ensure user exists
        const [users] = await pool.execute(
          'SELECT id FROM users WHERE id = ?',
          [userId]
        );
        if (users.length === 0) {
          return res.status(404).json({ error: 'User not found' });
        }
  
        const descriptorJson = JSON.stringify(descriptor);
  
        // Save to users table
        await pool.execute(
          `UPDATE users 
           SET face_descriptor = ?, is_verified = 1, verified_at = NOW() 
           WHERE id = ?`,
          [descriptorJson, userId]
        );
  
        console.log(`✅ Face enrolled for user ${userId}`);
        res.json({
          success: true,
          message: 'Face descriptor saved successfully',
          userId: parseInt(userId),
        });
      } catch (error) {
        console.error('Face enrol error:', error);
        res.status(500).json({ error: error.message });
      }
    });
  
    // ── Verify face descriptor ───────────────────────────────────────────────
    // Called during transactions or high-security actions.
    // Compares incoming descriptor against stored one using cosine similarity.
    app.post('/api/users/:userId/verify-face', async (req, res) => {
      try {
        const { userId } = req.params;
        const { descriptor } = req.body;
  
        if (!descriptor || !Array.isArray(descriptor) || descriptor.length < 10) {
          return res.status(400).json({ error: 'Invalid face descriptor' });
        }
  
        // Get stored descriptor
        const [users] = await pool.execute(
          'SELECT face_descriptor, is_verified FROM users WHERE id = ?',
          [userId]
        );
  
        if (users.length === 0) {
          return res.status(404).json({ error: 'User not found' });
        }
  
        const user = users[0];
  
        if (!user.face_descriptor) {
          return res.status(404).json({
            error: 'No face registered for this user. Please enrol first.',
            code: 'NO_FACE_ENROLLED',
          });
        }
  
        const stored = JSON.parse(user.face_descriptor);
        const incoming = descriptor;
  
        if (stored.length !== incoming.length) {
          return res.status(400).json({
            error: 'Descriptor dimension mismatch',
            stored_len: stored.length,
            incoming_len: incoming.length,
          });
        }
  
        // Compare with cosine similarity
        const similarity = cosineSimilarity(stored, incoming);
  
        // Also check Euclidean distance as a secondary measure
        const eucDist = euclideanDistance(stored, incoming);
  
        // Threshold: 0.90 cosine similarity is a good balance
        // Tighten to 0.93+ for higher security
        const COSINE_THRESHOLD = 0.90;
        const verified = similarity >= COSINE_THRESHOLD;
  
        console.log(`Face verify for user ${userId}: similarity=${similarity.toFixed(4)}, dist=${eucDist.toFixed(4)}, result=${verified}`);
  
        // Log the attempt
        await pool.execute(
          `INSERT INTO face_verify_logs (user_id, similarity, euclidean_distance, result, created_at)
           VALUES (?, ?, ?, ?, NOW())
           ON DUPLICATE KEY UPDATE user_id = user_id`, // no-op on dup (no dup possible with AUTO_INCREMENT)
          [userId, similarity, eucDist, verified ? 1 : 0]
        ).catch(() => {
          // Non-fatal: log table may not exist yet
        });
  
        res.json({
          verified,
          similarity: parseFloat(similarity.toFixed(4)),
          message: verified ? 'Face matched successfully' : 'Face did not match',
        });
      } catch (error) {
        console.error('Face verify error:', error);
        res.status(500).json({ error: error.message });
      }
    });
  
    // ── Check if user has face enrolled ─────────────────────────────────────
    app.get('/api/users/:userId/face-status', async (req, res) => {
      try {
        const { userId } = req.params;
  
        const [users] = await pool.execute(
          'SELECT face_descriptor, is_verified, verified_at FROM users WHERE id = ?',
          [userId]
        );
  
        if (users.length === 0) {
          return res.status(404).json({ error: 'User not found' });
        }
  
        const user = users[0];
        res.json({
          has_face: !!user.face_descriptor,
          is_verified: !!user.is_verified,
          verified_at: user.verified_at,
        });
      } catch (error) {
        console.error('Face status error:', error);
        res.status(500).json({ error: error.message });
      }
    });
  
    // ── Delete / reset face data ─────────────────────────────────────────────
    app.delete('/api/users/:userId/face-descriptor', async (req, res) => {
      try {
        const { userId } = req.params;
  
        await pool.execute(
          'UPDATE users SET face_descriptor = NULL, is_verified = 0, verified_at = NULL WHERE id = ?',
          [userId]
        );
  
        res.json({ success: true, message: 'Face data removed' });
      } catch (error) {
        console.error('Face delete error:', error);
        res.status(500).json({ error: error.message });
      }
    });
  }
  
  // ─── Math helpers ─────────────────────────────────────────────────────────────
  
  /**
   * Cosine similarity between two equal-length float arrays.
   * Returns a value in [-1, 1]. Closer to 1 = more similar.
   */
  function cosineSimilarity(a, b) {
    let dot = 0, magA = 0, magB = 0;
    for (let i = 0; i < a.length; i++) {
      dot  += a[i] * b[i];
      magA += a[i] * a[i];
      magB += b[i] * b[i];
    }
    magA = Math.sqrt(magA);
    magB = Math.sqrt(magB);
    if (magA === 0 || magB === 0) return 0;
    return dot / (magA * magB);
  }
  
  /**
   * Euclidean distance between two equal-length float arrays.
   * Lower = more similar.
   */
  function euclideanDistance(a, b) {
    let sum = 0;
    for (let i = 0; i < a.length; i++) {
      sum += (a[i] - b[i]) ** 2;
    }
    return Math.sqrt(sum);
  }
  
  module.exports = { setupFaceRoutes };