import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/notifiers.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/views/pages/QR/qr_page.dart';
import 'package:fyptest1/services/secure_storage_service.dart';

class Navbar extends StatelessWidget {
  // Callback to tell HomePage to refresh after a QR transfer
  final VoidCallback? onQrTransferSuccess;

  const Navbar(
      {super.key, this.onQrTransferSuccess});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: selectedPageNotifier,
      builder: (context, selectedPage, child) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 12,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 64,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // ── 4 nav items ──────────────────────────────────────
                  Row(
                    children: [
                      _NavItem(
                        icon: CupertinoIcons.house,
                        activeIcon: CupertinoIcons.house_fill,
                        label: 'Home',
                        index: 0,
                        selected: selectedPage == 0,
                        onTap: () => selectedPageNotifier.value = 0,
                      ),
                      _NavItem(
                        icon: CupertinoIcons.creditcard,
                        activeIcon: CupertinoIcons.creditcard_fill,
                        label: 'Shared Wallet',
                        index: 1,
                        selected: selectedPage == 1,
                        onTap: () => selectedPageNotifier.value = 1,
                      ),
                      const Expanded(child: SizedBox()),
                      _NavItem(
                        icon: CupertinoIcons.doc_text,
                        activeIcon: CupertinoIcons.doc_text_fill,
                        label: 'Split Bill',
                        index: 2,
                        selected: selectedPage == 2,
                        onTap: () => selectedPageNotifier.value = 2,
                      ),
                      _NavItem(
                        icon: CupertinoIcons.person_crop_circle,
                        activeIcon: CupertinoIcons.person_crop_circle_fill,
                        label: 'Recipients',
                        index: 3,
                        selected: selectedPage == 3,
                        onTap: () => selectedPageNotifier.value = 3,
                      ),
                    ],
                  ),

                  // ── Center QR button ─────────────────────────────────
                  Positioned(
                    top: -20,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GestureDetector(
                        onTap: () async {
                          final session =
                              await SecureStorageService.getUserSession();
                          if (session == null) return;
                          final userId = session['userId'] as int;
                          final username = session['username'] as String? ?? '';
                          String fullName = username;
                          try {
                            final user = await ApiService.getUser(userId);
                            fullName = user.username;
                          } catch (_) {}
                          if (context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => QRPage(
                                  userId: userId,
                                  username: username,
                                  fullName: fullName,
                                ),
                              ),
                            ).then((result) {
                              // QRPage pops with true when a transfer succeeds
                              if (result == true) {
                                onQrTransferSuccess?.call();
                              }
                            });
                          }
                        },
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryPinkGradient,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryPink.withOpacity(0.45),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            CupertinoIcons.qrcode_viewfinder,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? activeIcon : icon,
              size: 22,
              color: selected
                  ? AppColors.primaryPink
                  : AppColors.getTextSecondaryColor(context),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? AppColors.primaryPink
                      : AppColors.getTextSecondaryColor(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
