// shared-wallet-routes.js

function setupSharedWalletRoutes(app, pool) {

  // ── CREATE WALLET ─────────────────────────────────────────────────────────
  app.post('/api/shared-wallets', async (req, res) => {
    const { userId, name, currencyCode, invitedUserIds = [] } = req.body;
    if (!userId || !name || !currencyCode) {
      return res.status(400).json({ error: 'userId, name, currencyCode required' });
    }

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      const walletId = `SW-${Date.now()}-${Math.random().toString(36).substr(2, 6).toUpperCase()}`;
      await conn.query(
        `INSERT INTO shared_wallets (wallet_id, name, currency_code, created_by, status, balance)
         VALUES (?, ?, ?, ?, 'pending', 0.00)`,
        [walletId, name, currencyCode, userId]
      );

      await conn.query(
        `INSERT INTO shared_wallet_members (wallet_id, user_id, role, status)
         VALUES (?, ?, 'owner', 'active')`,
        [walletId, userId]
      );

      for (const invitedId of invitedUserIds) {
        if (invitedId !== userId) {
          await conn.query(
            `INSERT INTO shared_wallet_members (wallet_id, user_id, role, status)
             VALUES (?, ?, 'member', 'pending')`,
            [walletId, invitedId]
          );
        }
      }

      for (const invitedId of invitedUserIds) {
        if (invitedId !== userId) {
          try {
            await conn.query(
              `INSERT INTO shared_wallet_notifications
                 (wallet_id, user_id, title, body, type, is_read, created_at)
               VALUES (?, ?, ?, ?, 'invite', 0, NOW())`,
              [walletId, invitedId, 'Shared Wallet Invitation',
                `You've been invited to join "${name}" shared wallet.`]
            );
          } catch (_) { }
        }
      }
      await conn.commit();
      res.json({ success: true, walletId, message: 'Shared wallet created' });
    } catch (err) {
      await conn.rollback();
      console.error('Create shared wallet error:', err);
      res.status(500).json({ error: 'Failed to create shared wallet' });
    } finally {
      conn.release();
    }
  });

  // ── GET USER'S WALLETS ────────────────────────────────────────────────────
  app.get('/api/shared-wallets/user/:userId', async (req, res) => {
    const { userId } = req.params;
    try {
      const [wallets] = await pool.query(
        `SELECT sw.*, swm.role, swm.status AS member_status,
                (SELECT COUNT(*) FROM shared_wallet_members WHERE wallet_id = sw.wallet_id AND status = 'active') AS active_member_count,
                (SELECT COUNT(*) FROM shared_wallet_members WHERE wallet_id = sw.wallet_id) AS total_member_count,
                u.username AS created_by_username
         FROM shared_wallets sw
         JOIN shared_wallet_members swm ON sw.wallet_id = swm.wallet_id
         JOIN users u ON sw.created_by = u.id
         WHERE swm.user_id = ? AND sw.status != 'closed'
         ORDER BY sw.created_at DESC`,
        [userId]
      );
      res.json(wallets);
    } catch (err) {
      console.error('Get wallets error:', err);
      res.status(500).json({ error: 'Failed to get wallets' });
    }
  });

  // ── GET RECENTLY CLOSED WALLETS (for home page close success popup) ─────────
  app.get('/api/shared-wallets/user/:userId/recently-closed', async (req, res) => {
    const { userId } = req.params;
    try {
      const [wallets] = await pool.query(
        `SELECT sw.wallet_id, sw.name, sw.currency_code, sw.updated_at
         FROM shared_wallets sw
         JOIN shared_wallet_members swm ON sw.wallet_id = swm.wallet_id
         WHERE swm.user_id = ?
           AND sw.status = 'closed'
           AND sw.updated_at >= NOW() - INTERVAL 7 DAY
         ORDER BY sw.updated_at DESC`,
        [userId]
      );
      res.json(wallets);
    } catch (err) {
      console.error('Get recently closed wallets error:', err);
      res.status(500).json({ error: 'Failed to get recently closed wallets' });
    }
  });

  // ── GET PENDING INVITATIONS ───────────────────────────────────────────────
  app.get('/api/shared-wallets/invitations/:userId', async (req, res) => {
    const { userId } = req.params;
    try {
      const [invitations] = await pool.query(
        `SELECT sw.wallet_id, sw.name, sw.currency_code, sw.created_at,
                u.username AS invited_by_username, u.email AS invited_by_email,
                swm.created_at AS invited_at,
                (SELECT COUNT(*) FROM shared_wallet_members WHERE wallet_id = sw.wallet_id AND status = 'active') AS active_members
         FROM shared_wallet_members swm
         JOIN shared_wallets sw ON swm.wallet_id = sw.wallet_id
         JOIN users u ON sw.created_by = u.id
         WHERE swm.user_id = ? AND swm.status = 'pending'
         ORDER BY swm.created_at DESC`,
        [userId]
      );
      res.json(invitations);
    } catch (err) {
      console.error('Get invitations error:', err);
      res.status(500).json({ error: 'Failed to get invitations' });
    }
  });

  // ── GET WALLET DETAIL ─────────────────────────────────────────────────────
  app.get('/api/shared-wallets/:walletId', async (req, res) => {
    const { walletId } = req.params;
    const { userId } = req.query;
    try {
      const [membership] = await pool.query(
        `SELECT * FROM shared_wallet_members WHERE wallet_id = ? AND user_id = ?`,
        [walletId, userId]
      );
      if (!membership.length) return res.status(403).json({ error: 'Not a member' });

      const [wallets] = await pool.query(
        `SELECT sw.*, u.username AS created_by_username
         FROM shared_wallets sw
         JOIN users u ON sw.created_by = u.id
         WHERE sw.wallet_id = ?`, [walletId]
      );
      if (!wallets.length) return res.status(404).json({ error: 'Wallet not found' });

      const [members] = await pool.query(
        `SELECT swm.user_id, swm.role, swm.status, swm.joined_at,
                u.username, u.email
         FROM shared_wallet_members swm
         JOIN users u ON swm.user_id = u.id
         WHERE swm.wallet_id = ?
         ORDER BY swm.joined_at ASC`, [walletId]
      );

      const [transactions] = await pool.query(
        `SELECT swt.*, u.username
         FROM shared_wallet_transactions swt
         JOIN users u ON swt.user_id = u.id
         WHERE swt.wallet_id = ?
         ORDER BY swt.created_at DESC
         LIMIT 50`, [walletId]
      );

      res.json({ wallet: wallets[0], members, transactions });
    } catch (err) {
      console.error('Get wallet detail error:', err);
      res.status(500).json({ error: 'Failed to get wallet detail' });
    }
  });

  // ── RESPOND TO INVITATION ─────────────────────────────────────────────────
  app.post('/api/shared-wallets/:walletId/respond', async (req, res) => {
    const { walletId } = req.params;
    const { userId, action } = req.body;
    if (!['accept', 'decline'].includes(action)) {
      return res.status(400).json({ error: 'action must be accept or decline' });
    }

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      if (action === 'decline') {
        await conn.query(
          `DELETE FROM shared_wallet_members WHERE wallet_id = ? AND user_id = ?`,
          [walletId, userId]
        );

        const [remaining] = await conn.query(
          `SELECT COUNT(*) AS cnt FROM shared_wallet_members WHERE wallet_id = ?`,
          [walletId]
        );

        if (remaining[0].cnt <= 1) {
          await conn.query(
            `UPDATE shared_wallets SET status = 'closed' WHERE wallet_id = ?`,
            [walletId]
          );
        }
      } else {
        await conn.query(
          `UPDATE shared_wallet_members SET status = 'active', joined_at = NOW()
           WHERE wallet_id = ? AND user_id = ?`,
          [walletId, userId]
        );

        const [activeMembers] = await conn.query(
          `SELECT COUNT(*) AS cnt FROM shared_wallet_members
           WHERE wallet_id = ? AND status = 'active'`, [walletId]
        );
        if (activeMembers[0].cnt >= 2) {
          await conn.query(
            `UPDATE shared_wallets SET status = 'active' WHERE wallet_id = ?`, [walletId]
          );
        }
      }

      await conn.commit();
      try {
        const [walletInfo] = await pool.query(
          `SELECT sw.name, sw.created_by FROM shared_wallets sw WHERE sw.wallet_id = ?`,
          [walletId]
        );
        const [responderInfo] = await pool.query(
          `SELECT username FROM users WHERE id = ?`,
          [userId]
        );
        const walletName = walletInfo[0]?.name ?? 'your wallet';
        const responderName = responderInfo[0]?.username ?? 'A member';
        const ownerId = walletInfo[0]?.created_by;

        if (ownerId && ownerId !== userId) {
          await pool.query(
            `INSERT INTO shared_wallet_notifications
               (wallet_id, user_id, title, body, type, is_read, created_at)
             VALUES (?, ?, ?, ?, ?, 0, NOW())`,
            [
              walletId,
              ownerId,
              action === 'accept' ? 'Member Joined!' : 'Invitation Declined',
              action === 'accept'
                ? `${responderName} has accepted your invitation to "${walletName}".`
                : `${responderName} has declined your invitation to "${walletName}".`,
              action === 'accept' ? 'member_joined' : 'member_declined'
            ]
          );
        }
      } catch (_) { }

      res.json({ success: true, action });
    } catch (err) {
      await conn.rollback();
      console.error('Respond invitation error:', err);
      res.status(500).json({ error: 'Failed to respond to invitation' });
    } finally {
      conn.release();
    }
  });

  // ── TOP UP ────────────────────────────────────────────────────────────────
  app.post('/api/shared-wallets/:walletId/topup', async (req, res) => {
    const { walletId } = req.params;
    const { userId, amount, source } = req.body;
    if (!userId || !amount || amount <= 0) {
      return res.status(400).json({ error: 'userId and valid amount required' });
    }

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      const [wallets] = await conn.query(
        `SELECT * FROM shared_wallets WHERE wallet_id = ? AND status = 'active'`, [walletId]
      );
      if (!wallets.length) {
        await conn.rollback();
        return res.status(404).json({ error: 'Active wallet not found' });
      }
      const wallet = wallets[0];

      const [membership] = await conn.query(
        `SELECT * FROM shared_wallet_members WHERE wallet_id = ? AND user_id = ? AND status = 'active'`,
        [walletId, userId]
      );
      if (!membership.length) {
        await conn.rollback();
        return res.status(403).json({ error: 'Not an active member' });
      }

      if (source === 'personal') {
        const [personalAcc] = await conn.query(
          `SELECT * FROM user_currency_accounts
           WHERE user_id = ? AND currency_code = ? AND is_active = 1`,
          [userId, wallet.currency_code]
        );
        if (!personalAcc.length || personalAcc[0].balance < amount) {
          await conn.rollback();
          return res.status(400).json({ error: 'Insufficient personal balance' });
        }

        await conn.query(
          `UPDATE user_currency_accounts SET balance = balance - ?
           WHERE user_id = ? AND currency_code = ?`,
          [amount, userId, wallet.currency_code]
        );

        const [acc] = await conn.query(
          `SELECT balance FROM user_currency_accounts
           WHERE user_id = ? AND currency_code = ?`,
          [userId, wallet.currency_code]
        );
        const balBefore = parseFloat(personalAcc[0].balance);
        const balAfter = parseFloat(acc[0].balance);

        await conn.query(
          `INSERT INTO user_transactions
             (user_id, transaction_type, amount, currency_code,
              description, balance_before, balance_after, created_at)
           VALUES (?, 'transfer_out', ?, ?, ?, ?, ?, NOW() + INTERVAL 2 SECOND)`,
          [userId, amount, wallet.currency_code,
            `Sent to ${wallet.name} | Shared Wallet Top-up`,
            balBefore, balAfter]
        );
      }

      await conn.query(
        `UPDATE shared_wallets SET balance = balance + ? WHERE wallet_id = ?`,
        [amount, walletId]
      );

      const refId = `SWT-${Date.now()}-${Math.random().toString(36).substr(2, 4).toUpperCase()}`;
      await conn.query(
        `INSERT INTO shared_wallet_transactions
           (wallet_id, user_id, type, amount, description, reference_id)
         VALUES (?, ?, 'topup', ?, ?, ?)`,
        [walletId, userId, amount, `Top-up by member`, refId]
      );

      await conn.commit();
      res.json({ success: true, referenceId: refId });
    } catch (err) {
      await conn.rollback();
      console.error('Top-up error:', err);
      res.status(500).json({ error: 'Top-up failed' });
    } finally {
      conn.release();
    }
  });

  // ── ALL TRANSACTIONS ──────────────────────────────────────────────────────
  app.get('/api/shared-wallets/:walletId/all-transactions', async (req, res) => {
    const { walletId } = req.params;
    const { userId } = req.query;

    try {
      const [membership] = await pool.query(
        `SELECT * FROM shared_wallet_members WHERE wallet_id = ? AND user_id = ?`,
        [walletId, userId]
      );
      if (!membership.length) {
        return res.status(403).json({ error: 'Not a member' });
      }

      const [transactions] = await pool.query(
        `SELECT swt.*, u.username
         FROM shared_wallet_transactions swt
         JOIN users u ON swt.user_id = u.id
         WHERE swt.wallet_id = ?
         ORDER BY swt.created_at DESC`,
        [walletId]
      );

      res.json({ success: true, transactions });
    } catch (err) {
      console.error('Get all transactions error:', err);
      res.status(500).json({ error: 'Failed to get transactions' });
    }
  });

  // ── RECORD EXPENSE ────────────────────────────────────────────────────────
  app.post('/api/shared-wallets/:walletId/expense', async (req, res) => {
    const { walletId } = req.params;
    const { userId, amount, description, splitType } = req.body;

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      const [wallets] = await conn.query(
        `SELECT * FROM shared_wallets WHERE wallet_id = ? AND status = 'active'`, [walletId]
      );
      if (!wallets.length) {
        await conn.rollback();
        return res.status(404).json({ error: 'Wallet not found' });
      }
      const wallet = wallets[0];

      if (wallet.balance < amount) {
        await conn.rollback();
        return res.status(400).json({ error: 'Insufficient wallet balance' });
      }

      await conn.query(
        `UPDATE shared_wallets SET balance = balance - ? WHERE wallet_id = ?`,
        [amount, walletId]
      );

      const refId = `SWE-${Date.now()}-${Math.random().toString(36).substr(2, 4).toUpperCase()}`;
      await conn.query(
        `INSERT INTO shared_wallet_transactions
           (wallet_id, user_id, type, amount, description, reference_id, split_type)
         VALUES (?, ?, 'expense', ?, ?, ?, ?)`,
        [walletId, userId, amount, description || 'Expense', refId, splitType || 'none']
      );

      await conn.commit();
      res.json({ success: true, referenceId: refId });
    } catch (err) {
      await conn.rollback();
      console.error('Expense error:', err);
      res.status(500).json({ error: 'Failed to record expense' });
    } finally {
      conn.release();
    }
  });

  // ── INVITE MEMBER ─────────────────────────────────────────────────────────
  app.post('/api/shared-wallets/:walletId/invite', async (req, res) => {
    const { walletId } = req.params;
    const { userId, invitedUserId } = req.body;

    const conn = await pool.getConnection();
    try {
      const [membership] = await conn.query(
        `SELECT * FROM shared_wallet_members WHERE wallet_id = ? AND user_id = ? AND role = 'owner'`,
        [walletId, userId]
      );
      if (!membership.length) {
        conn.release();
        return res.status(403).json({ error: 'Only owner can invite' });
      }

      const [existing] = await conn.query(
        `SELECT * FROM shared_wallet_members WHERE wallet_id = ? AND user_id = ?`,
        [walletId, invitedUserId]
      );
      if (existing.length) {
        conn.release();
        return res.status(400).json({ error: 'User already a member' });
      }

      await conn.query(
        `INSERT INTO shared_wallet_members (wallet_id, user_id, role, status)
         VALUES (?, ?, 'member', 'pending')`,
        [walletId, invitedUserId]
      );

      conn.release();
      res.json({ success: true });
    } catch (err) {
      conn.release();
      console.error('Invite error:', err);
      res.status(500).json({ error: 'Failed to invite member' });
    }
  });

  // ── LEAVE WALLET ──────────────────────────────────────────────────────────
  app.post('/api/shared-wallets/:walletId/leave', async (req, res) => {
    const { walletId } = req.params;
    const { userId } = req.body;

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      const [membership] = await conn.query(
        `SELECT * FROM shared_wallet_members WHERE wallet_id = ? AND user_id = ?`,
        [walletId, userId]
      );
      if (!membership.length) {
        await conn.rollback();
        return res.status(404).json({ error: 'Not a member' });
      }
      if (membership[0].role === 'owner') {
        await conn.rollback();
        return res.status(400).json({ error: 'Owner cannot leave. Transfer ownership first.' });
      }

      await conn.query(
        `DELETE FROM shared_wallet_members WHERE wallet_id = ? AND user_id = ?`,
        [walletId, userId]
      );

      await conn.commit();
      res.json({ success: true });
    } catch (err) {
      await conn.rollback();
      console.error('Leave wallet error:', err);
      res.status(500).json({ error: 'Failed to leave wallet' });
    } finally {
      conn.release();
    }
  });

  // ── INITIATE CLOSE REQUEST ────────────────────────────────────────────────
  app.post('/api/shared-wallets/:walletId/close-request', async (req, res) => {
    const { walletId } = req.params;
    const { userId, distributionMode, distribution } = req.body;

    const conn = await pool.getConnection();
    try {
      const [ownership] = await conn.query(
        `SELECT * FROM shared_wallet_members
         WHERE wallet_id = ? AND user_id = ? AND role = 'owner' AND status = 'active'`,
        [walletId, userId]
      );
      if (!ownership.length) {
        conn.release();
        return res.status(403).json({ error: 'Only the owner can initiate close' });
      }

      // Allow re-initiating from both 'active' and 'closing' (after rejection)
      const [wallets] = await conn.query(
        `SELECT * FROM shared_wallets WHERE wallet_id = ? AND status IN ('active', 'closing')`,
        [walletId]
      );
      if (!wallets.length) {
        conn.release();
        return res.status(404).json({ error: 'Wallet not found or already closed' });
      }

      await conn.beginTransaction();

      // Cancel any existing pending OR rejected close request
      await conn.query(
        `UPDATE shared_wallet_close_requests SET status = 'cancelled'
         WHERE wallet_id = ? AND status IN ('pending', 'rejected')`,
        [walletId]
      );

      const [result] = await conn.query(
        `INSERT INTO shared_wallet_close_requests
           (wallet_id, initiated_by, distribution_mode, distribution_json, status)
         VALUES (?, ?, ?, ?, 'pending')`,
        [walletId, userId, distributionMode, JSON.stringify(distribution)]
      );
      const requestId = result.insertId;

      const [members] = await conn.query(
        `SELECT user_id FROM shared_wallet_members
         WHERE wallet_id = ? AND status = 'active'`,
        [walletId]
      );

      for (const m of members) {
        const isOwner = m.user_id === userId;
        await conn.query(
          `INSERT INTO shared_wallet_close_votes (request_id, user_id, vote)
           VALUES (?, ?, ?)`,
          [requestId, m.user_id, isOwner ? 'approve' : null]
        );
      }

      await conn.query(
        `UPDATE shared_wallets SET status = 'closing' WHERE wallet_id = ?`,
        [walletId]
      );

      const walletName = wallets[0].name;

      for (const m of members) {
        if (m.user_id !== userId) {
          try {
            await conn.query(
              `INSERT INTO shared_wallet_notifications
                 (wallet_id, user_id, title, body, type, is_read, created_at)
               VALUES (?, ?, ?, ?, 'close_request', 0, NOW())`,
              [
                walletId,
                m.user_id,
                'Wallet Close Request',
                `The owner has requested to close "${walletName}". Please approve or reject.`
              ]
            );
          } catch (_) { }
        }
      }

      await conn.commit();
      res.json({ success: true, requestId });
    } catch (err) {
      await conn.rollback();
      console.error('Close request error:', err);
      res.status(500).json({ error: 'Failed to initiate close request' });
    } finally {
      conn.release();
    }
  });

  // ── GET CLOSE REQUEST STATUS ──────────────────────────────────────────────
  // *** KEY FIX: fetch both 'pending' AND 'rejected' so member/owner can see
  //     vote list even after someone rejects ***
  app.get('/api/shared-wallets/:walletId/close-request', async (req, res) => {
    const { walletId } = req.params;
    const { userId } = req.query;

    try {
      const [requests] = await pool.query(
        `SELECT cr.*, u.username AS initiated_by_username
         FROM shared_wallet_close_requests cr
         JOIN users u ON cr.initiated_by = u.id
         WHERE cr.wallet_id = ? AND cr.status IN ('pending', 'rejected')
         ORDER BY cr.created_at DESC LIMIT 1`,
        [walletId]
      );
      if (!requests.length) {
        return res.json({ hasRequest: false });
      }

      const req_row = requests[0];

      const [votes] = await pool.query(
        `SELECT cv.*, u.username
         FROM shared_wallet_close_votes cv
         JOIN users u ON cv.user_id = u.id
         WHERE cv.request_id = ?`,
        [req_row.id]
      );

      const distribution = JSON.parse(req_row.distribution_json);
      const myVote = votes.find(v => v.user_id == userId)?.vote ?? null;

      res.json({
        hasRequest: true,
        requestStatus: req_row.status,   // 'pending' or 'rejected'
        requestId: req_row.id,
        initiatedBy: req_row.initiated_by,
        initiatedByUsername: req_row.initiated_by_username,
        distributionMode: req_row.distribution_mode,
        distribution,
        votes: votes.map(v => ({
          userId: v.user_id,
          username: v.username,
          vote: v.vote,
          rejectReason: v.reject_reason ?? null,
          rejectMode: v.reject_mode ?? null,
        })),
        myVote,
        totalVotes: votes.length,
        approvedCount: votes.filter(v => v.vote === 'approve').length,
        rejectedCount: votes.filter(v => v.vote === 'reject').length,
        pendingCount: votes.filter(v => v.vote === null).length,
      });
    } catch (err) {
      console.error('Get close request error:', err);
      res.status(500).json({ error: 'Failed to get close request' });
    }
  });

  // ── VOTE ON CLOSE REQUEST ─────────────────────────────────────────────────
  app.post('/api/shared-wallets/:walletId/close-vote', async (req, res) => {
    const { walletId } = req.params;
    const { userId, approve, rejectReason, rejectMode } = req.body;

    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      // *** FIX: allow voting even if request is already 'rejected' by someone else
      //     (other members should still be able to cast their vote) ***
      const [requests] = await conn.query(
        `SELECT * FROM shared_wallet_close_requests
         WHERE wallet_id = ? AND status IN ('pending', 'rejected')
         ORDER BY created_at DESC LIMIT 1`,
        [walletId]
      );
      if (!requests.length) {
        await conn.rollback();
        conn.release();
        return res.status(404).json({ error: 'No active close request' });
      }
      const closeReq = requests[0];

      const voteValue = approve ? 'approve' : 'reject';
      await conn.query(
        `UPDATE shared_wallet_close_votes
         SET vote = ?, voted_at = NOW(), reject_reason = ?, reject_mode = ?
         WHERE request_id = ? AND user_id = ?`,
        [voteValue, rejectReason ?? null, rejectMode ?? null, closeReq.id, userId]
      );

      // ── Check votes after recording this vote ─────────────────────────────
      const [votes] = await conn.query(
        `SELECT vote FROM shared_wallet_close_votes WHERE request_id = ?`,
        [closeReq.id]
      );

      const pendingVotes = votes.filter(v => v.vote === null).length;
      const hasRejection = votes.some(v => v.vote === 'reject');
      const allApproved = votes.every(v => v.vote === 'approve');

      // Still waiting for more votes — keep status as-is, just return
      if (pendingVotes > 0) {
        // If someone just rejected but others haven't voted, keep 'pending'
        // so others can still vote
        if (closeReq.status === 'pending') {
          // leave as pending — no status change yet
        }
        await conn.commit();
        conn.release();

        try {
          const [voterInfo] = await pool.query(
            `SELECT username FROM users WHERE id = ?`, [userId]
          );
          const [walletInfo] = await pool.query(
            `SELECT name, created_by FROM shared_wallets WHERE wallet_id = ?`, [walletId]
          );
          const voterName = voterInfo[0]?.username ?? 'A member';
          const walletName = walletInfo[0]?.name ?? 'the wallet';
          const voteLabel = approve ? 'approved ✅' : 'rejected ❌';

          const [allMembers] = await pool.query(
            `SELECT user_id FROM shared_wallet_members WHERE wallet_id = ? AND status = 'active'`,
            [walletId]
          );
          for (const m of allMembers) {
            if (m.user_id !== userId) {
              await pool.query(
                `INSERT INTO shared_wallet_notifications
                   (wallet_id, user_id, title, body, type, is_read, created_at)
                 VALUES (?, ?, ?, ?, 'close_vote', 0, NOW())`,
                [
                  walletId, m.user_id,
                  'Close Request Vote',
                  `${voterName} has ${voteLabel} the close request for "${walletName}".`
                ]
              );
            }
          }
        

        if (ownerId) {
          await pool.query(
            `INSERT INTO shared_wallet_notifications
               (wallet_id, user_id, title, body, type, is_read, created_at)
             VALUES (?, ?, ?, ?, 'close_rejected', 0, NOW())`,
            [
              walletId, ownerId,
              'Close Request Rejected',
              `${voterName} has rejected your close request for "${walletName}".`
            ]
          );
        }
      } catch (_) { }

      return res.json({ success: true, action: 'voted', walletClosed: false });
    }

      // ── Everyone has voted now ────────────────────────────────────────────
      if (hasRejection) {
        await conn.query(
          `UPDATE shared_wallet_close_requests SET status = 'rejected' WHERE id = ?`,
          [closeReq.id]
        );
        await conn.commit();
        conn.release();

        try {
          const [voterInfo] = await pool.query(
            `SELECT username FROM users WHERE id = ?`, [userId]
          );
          const [walletInfo] = await pool.query(
            `SELECT name, created_by FROM shared_wallets WHERE wallet_id = ?`, [walletId]
          );
          
          console.log('🔴 hasRejection block hit');
          console.log('voterInfo:', voterInfo);
          console.log('walletInfo:', walletInfo);
          
          const voterName = voterInfo[0]?.username ?? 'A member';
          const walletName = walletInfo[0]?.name ?? 'the wallet';
          const ownerId = walletInfo[0]?.created_by;
          
          console.log('ownerId:', ownerId, 'userId (voter):', userId);

          const [allMembers] = await pool.query(
            `SELECT user_id FROM shared_wallet_members WHERE wallet_id = ? AND status = 'active'`,
            [walletId]
          );
          
          console.log('allMembers:', allMembers);

          for (const m of allMembers) {
            if (m.user_id !== userId && m.user_id !== ownerId) { // ✅ 同时排除 voter 和 owner
              await pool.query(
                `INSERT INTO shared_wallet_notifications
                   (wallet_id, user_id, title, body, type, is_read, created_at)
                 VALUES (?, ?, ?, ?, 'close_rejected', 0, NOW())`,
                [walletId, m.user_id,
                  'Close Request Rejected',
                  `${voterName} has rejected the close request for "${walletName}". The wallet remains open.`]
              );
            }
          }

          if (ownerId) {
            console.log('📨 Inserting owner notification for ownerId:', ownerId);
            const [insertResult] = await pool.query(
              `INSERT INTO shared_wallet_notifications
                 (wallet_id, user_id, title, body, type, is_read, created_at)
               VALUES (?, ?, ?, ?, 'close_rejected', 0, NOW())`,
              [walletId, ownerId,
                'Close Request Rejected',
                `${voterName} has rejected your close request for "${walletName}".`]
            );
            console.log('✅ Owner notification inserted:', insertResult);
          } else {
            console.log('❌ ownerId is null/undefined — notification skipped');
          }
        } catch (notifErr) {
          console.error('❌ Notification error:', notifErr); // ← 之前是 catch(_) 吞掉了错误
        }

        return res.json({ success: true, action: 'rejected', walletClosed: false });
      }

    // ── Everyone approved → execute distribution & close ──────────────────
    const distribution = JSON.parse(closeReq.distribution_json);
    const [wallets] = await conn.query(
      `SELECT * FROM shared_wallets WHERE wallet_id = ?`, [walletId]
    );
    const wallet = wallets[0];
    const currency = wallet.currency_code;

    for (const [recipientId, amount] of Object.entries(distribution)) {
      const amt = parseFloat(amount);
      if (amt <= 0) continue;

      const [accounts] = await conn.query(
        `SELECT * FROM user_currency_accounts
           WHERE user_id = ? AND currency_code = ? AND is_active = 1`,
        [recipientId, currency]
      );

      if (accounts.length) {
        const balBefore = parseFloat(accounts[0].balance);
        const balAfter = balBefore + amt;
        await conn.query(
          `UPDATE user_currency_accounts SET balance = balance + ?
             WHERE user_id = ? AND currency_code = ?`,
          [amt, recipientId, currency]
        );
        await conn.query(
          `INSERT INTO user_transactions
               (user_id, transaction_type, amount, currency_code,
                description, balance_before, balance_after)
             VALUES (?, 'transfer_in', ?, ?, ?, ?, ?)`,
          [recipientId, amt, currency,
            `Received from ${wallet.name} | Close Wallet`,
            balBefore, balAfter]
        );
      } else {
        await conn.query(
          `INSERT INTO user_currency_accounts
               (user_id, currency_code, balance, is_active)
             VALUES (?, ?, ?, 1)
             ON DUPLICATE KEY UPDATE balance = balance + ?`,
          [recipientId, currency, amt, amt]
        );
        const [newAcc] = await conn.query(
          `SELECT balance FROM user_currency_accounts
             WHERE user_id = ? AND currency_code = ?`,
          [recipientId, currency]
        );
        const balAfterNew = parseFloat(newAcc[0].balance);
        await conn.query(
          `INSERT INTO user_transactions
               (user_id, transaction_type, amount, currency_code,
                description, balance_before, balance_after)
             VALUES (?, 'transfer_in', ?, ?, ?, ?, ?)`,
          [recipientId, amt, currency,
            `Received from ${wallet.name} | Close Wallet`,
            balAfterNew - amt, balAfterNew]
        );
      }
    }

    await conn.query(
      `UPDATE shared_wallets SET status = 'closed', balance = 0 WHERE wallet_id = ?`,
      [walletId]
    );
    await conn.query(
      `UPDATE shared_wallet_close_requests SET status = 'completed' WHERE id = ?`,
      [closeReq.id]
    );

    await conn.query(
      `INSERT INTO shared_wallet_transactions
           (wallet_id, user_id, type, amount, description, reference_id)
         VALUES (?, ?, 'expense', ?, 'Wallet closed - balance distributed', ?)`,
      [walletId, userId, wallet.balance, `SWC-${Date.now()}`]
    );

    const [allMembers] = await conn.query(
      `SELECT user_id FROM shared_wallet_members WHERE wallet_id = ?`,
      [walletId]
    );
    for (const m of allMembers) {
      if (m.user_id !== userId) {
        try {
          await conn.query(
            `INSERT INTO shared_wallet_notifications
                 (wallet_id, user_id, title, body, type, is_read, created_at)
               VALUES (?, ?, ?, ?, 'close_approved', 0, NOW())`,
            [
              walletId,
              m.user_id,
              'Wallet Closed',
              `"${wallet.name}" has been closed. Your balance has been distributed.`
            ]
          );
        } catch (_) { }
      }
    }

    await conn.commit();
    res.json({ success: true, action: 'approved', walletClosed: true });
  } catch (err) {
    await conn.rollback();
    console.error('Vote close error:', err);
    res.status(500).json({ error: 'Failed to process vote' });
  } finally {
    conn.release();
  }
});

// ── SMART REFUND PREVIEW ──────────────────────────────────────────────────
app.get('/api/shared-wallets/:walletId/smart-refund', async (req, res) => {
  const { walletId } = req.params;
  const { userId } = req.query;

  try {
    const [membership] = await pool.query(
      `SELECT * FROM shared_wallet_members
         WHERE wallet_id = ? AND user_id = ? AND status = 'active'`,
      [walletId, userId]
    );
    if (!membership.length) {
      return res.status(403).json({ error: 'Not a member' });
    }

    const [wallets] = await pool.query(
      `SELECT balance FROM shared_wallets WHERE wallet_id = ?`, [walletId]
    );
    const totalBalance = parseFloat(wallets[0].balance);

    const [topups] = await pool.query(
      `SELECT user_id, COALESCE(SUM(amount), 0) AS total
         FROM shared_wallet_transactions
         WHERE wallet_id = ? AND type = 'topup'
         GROUP BY user_id`,
      [walletId]
    );

    const [expenses] = await pool.query(
      `SELECT user_id, COALESCE(SUM(amount), 0) AS total
         FROM shared_wallet_transactions
         WHERE wallet_id = ? AND type = 'expense'
         GROUP BY user_id`,
      [walletId]
    );

    const [members] = await pool.query(
      `SELECT swm.user_id, u.username
         FROM shared_wallet_members swm
         JOIN users u ON swm.user_id = u.id
         WHERE swm.wallet_id = ? AND swm.status = 'active'`,
      [walletId]
    );

    const topupMap = Object.fromEntries(topups.map(t => [t.user_id, parseFloat(t.total)]));
    const expenseMap = Object.fromEntries(expenses.map(e => [e.user_id, parseFloat(e.total)]));

    let netMap = {};
    for (const m of members) {
      const uid = m.user_id;
      netMap[uid] = (topupMap[uid] || 0) - (expenseMap[uid] || 0);
    }

    const positiveTotal = Object.values(netMap).reduce((s, v) => s + Math.max(0, v), 0);

    let result = members.map(m => {
      const uid = m.user_id;
      const net = netMap[uid] || 0;
      let refund = 0;
      if (positiveTotal > 0 && net > 0) {
        refund = (net / positiveTotal) * totalBalance;
      }
      return {
        user_id: uid,
        username: m.username,
        total_topup: topupMap[uid] || 0,
        total_expense: expenseMap[uid] || 0,
        net_contribution: net,
        refund: Math.round(refund * 100) / 100,
      };
    });

    const totalRefund = result.reduce((s, r) => s + r.refund, 0);
    const diff = Math.round((totalBalance - totalRefund) * 100) / 100;
    if (diff !== 0 && result.length > 0) {
      const topContrib = result.reduce((a, b) =>
        a.net_contribution > b.net_contribution ? a : b
      );
      topContrib.refund = Math.round((topContrib.refund + diff) * 100) / 100;
    }

    res.json(result);
  } catch (err) {
    console.error('Smart refund error:', err);
    res.status(500).json({ error: 'Failed to calculate smart refund' });
  }
});

// ── CANCEL CLOSE REQUEST ──────────────────────────────────────────────────
// *** FIX: also cancels 'rejected' status requests ***
app.post('/api/shared-wallets/:walletId/close-cancel', async (req, res) => {
  const { walletId } = req.params;
  const { userId } = req.body;

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    const [ownership] = await conn.query(
      `SELECT * FROM shared_wallet_members
         WHERE wallet_id = ? AND user_id = ? AND role = 'owner'`,
      [walletId, userId]
    );
    if (!ownership.length) {
      await conn.rollback();
      conn.release();
      return res.status(403).json({ error: 'Only owner can cancel' });
    }

    // Cancel both pending and rejected requests
    await conn.query(
      `UPDATE shared_wallet_close_requests SET status = 'cancelled'
         WHERE wallet_id = ? AND status IN ('pending', 'rejected')`,
      [walletId]
    );
    await conn.query(
      `UPDATE shared_wallets SET status = 'active' WHERE wallet_id = ?`,
      [walletId]
    );

    await conn.commit();
    res.json({ success: true });
  } catch (err) {
    await conn.rollback();
    console.error('Cancel close error:', err);
    res.status(500).json({ error: 'Failed to cancel close request' });
  } finally {
    conn.release();
  }
});

app.post('/api/shared-wallets/:walletId/notify-members', async (req, res) => {
  const { walletId } = req.params;
  const { senderUserId, type, amount, currency, walletName, merchantName } = req.body;

  try {
    const [sender] = await pool.query(
      `SELECT username FROM users WHERE id = ?`, [senderUserId]
    );
    if (!sender.length) {
      return res.status(404).json({ error: 'Sender not found' });
    }
    const senderName = sender[0].username;

    // ← No fcm_token here
    const [members] = await pool.query(
      `SELECT swm.user_id, u.username
         FROM shared_wallet_members swm
         JOIN users u ON swm.user_id = u.id
         WHERE swm.wallet_id = ?
           AND swm.status = 'active'
           AND swm.user_id != ?`,
      [walletId, senderUserId]
    );


    const title = type === 'topup' ? 'Reload Successful' : 'Payment Successful';

    for (const member of members) {
      const body = type === 'topup'
        ? `${currency} ${parseFloat(amount).toFixed(2)} has been reloaded to your ${walletName} balance by ${senderName}.`
        : `${senderName} have paid ${currency} ${parseFloat(amount).toFixed(2)} to ${merchantName} using ${walletName}.`;

      await pool.query(
        `INSERT INTO shared_wallet_notifications
             (wallet_id, user_id, title, body, type, is_read, created_at)
           VALUES (?, ?, ?, ?, ?, 0, NOW())`,
        [walletId, member.user_id, title, body, type]
      );
    }

    res.json({ success: true, notified: members.length });
  } catch (err) {
    console.error('Notify members error:', err);
    res.status(500).json({ error: 'Failed to notify members' });
  }
});
// ── GET MEMBER NOTIFICATIONS ──────────────────────────────────────────────
app.get('/api/shared-wallets/notifications/:userId', async (req, res) => {
  const { userId } = req.params;
  try {
    const [notifications] = await pool.query(
      `SELECT n.*, sw.name as wallet_name
       FROM shared_wallet_notifications n
       JOIN shared_wallets sw ON n.wallet_id = sw.wallet_id
       WHERE n.user_id = ? 
       ORDER BY n.created_at DESC
       LIMIT 50`,
      [userId]
    );
    res.json(notifications);
  } catch (err) {
    res.status(500).json({ error: 'Failed to get notifications' });
  }
});

// ── MARK NOTIFICATIONS READ ───────────────────────────────────────────────
app.put('/api/shared-wallets/notifications/:userId/read', async (req, res) => {
  const { userId } = req.params;
  const { walletId } = req.body; // optional: mark only this wallet's notifs
  try {
    const query = walletId
      ? `UPDATE shared_wallet_notifications SET is_read = 1 
         WHERE user_id = ? AND wallet_id = ?`
      : `UPDATE shared_wallet_notifications SET is_read = 1 WHERE user_id = ?`;
    const params = walletId ? [userId, walletId] : [userId];
    await pool.query(query, params);
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ error: 'Failed to mark read' });
  }
});

// ── SHARED WALLET PAYMENT LIMITS ──────────────────────────────────────────
app.get('/api/shared-wallets/:walletId/limits', async (req, res) => {
  const { walletId } = req.params;
  try {
    const [rows] = await pool.query(
      `SELECT * FROM shared_wallet_limits WHERE wallet_id = ?`, [walletId]
    );
    if (!rows.length) {
      return res.json({
        per_payment_limit: 1000,
        daily_payment_limit: 5000,
      });
    }
    res.json(rows[0]);
  } catch (err) {
    console.error('Get wallet limits error:', err);
    res.status(500).json({ error: 'Failed to get wallet limits' });
  }
});

app.put('/api/shared-wallets/:walletId/limits', async (req, res) => {
  const { walletId } = req.params;
  const { userId, per_payment_limit, daily_payment_limit } = req.body;

  try {
    const [ownership] = await pool.query(
      `SELECT * FROM shared_wallet_members
         WHERE wallet_id = ? AND user_id = ? AND role = 'owner'`,
      [walletId, userId]
    );
    if (!ownership.length) {
      return res.status(403).json({ error: 'Only owner can update limits' });
    }

    await pool.query(
      `INSERT INTO shared_wallet_limits (wallet_id, per_payment_limit, daily_payment_limit)
         VALUES (?, ?, ?)
         ON DUPLICATE KEY UPDATE
           per_payment_limit = ?, daily_payment_limit = ?`,
      [walletId, per_payment_limit, daily_payment_limit,
        per_payment_limit, daily_payment_limit]
    );

    res.json({ success: true });
  } catch (err) {
    console.error('Update wallet limits error:', err);
    res.status(500).json({ error: 'Failed to update wallet limits' });
  }
});

console.log('✅ Shared wallet routes setup complete');
}

module.exports = { setupSharedWalletRoutes };