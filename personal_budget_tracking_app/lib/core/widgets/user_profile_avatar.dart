import 'package:flutter/material.dart';

import '../../features/auth/presentation/pages/login_page.dart';
import '../services/auth_service.dart';

class UserProfileAvatar extends StatefulWidget {
  const UserProfileAvatar({super.key, this.radius = 16});

  final double radius;

  @override
  State<UserProfileAvatar> createState() => _UserProfileAvatarState();
}

class _UserProfileAvatarState extends State<UserProfileAvatar> {
  static const _authService = AuthService();
  late final _profile = _authService.getCurrentUserProfile();

  String _name(Map<String, dynamic>? profile) =>
      (profile?['username'] ?? profile?['full_name'] ?? profile?['name'])
          ?.toString()
          .trim() ??
      '';

  Widget _avatar(Map<String, dynamic>? profile, double radius) {
    final name = _name(profile);
    final email = profile?['email']?.toString().trim() ?? '';
    final label = name.isEmpty ? email : name;
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF7956C9),
      child: label.isEmpty
          ? Icon(Icons.person_outline, color: Colors.white, size: radius)
          : Text(
              label.characters.first.toUpperCase(),
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: radius * 0.8,
              ),
            ),
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          backgroundColor: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFDECEC),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.logout,
                    color: Color(0xFFD14343),
                    size: 26,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Log out?',
                  style: TextStyle(
                    color: Color(0xFF17231F),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Are you sure you want to log out of your account?',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF718078), fontSize: 14),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                          },
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFE2E9E5)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              color: Color(0xFF17231F),
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: () async {
                            Navigator.pop(dialogContext);
                            await _performLogout(context);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFD14343),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text(
                            'Log out',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openProfileMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E9E5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                FutureBuilder<Map<String, dynamic>?>(
                  future: _profile,
                  builder: (context, snapshot) {
                    final profile = snapshot.data;
                    final email = profile?['email']?.toString().trim() ?? '';
                    return Column(
                      children: [
                        _avatar(profile, 32),
                        const SizedBox(height: 12),
                        Text(
                          _name(profile).isEmpty ? 'Account' : _name(profile),
                          style: const TextStyle(
                            color: Color(0xFF17231F),
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (email.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            email,
                            style: const TextStyle(
                              color: Color(0xFF718078),
                              fontSize: 14,
                            ),
                          ),
                        ] else if (snapshot.connectionState ==
                            ConnectionState.done)
                          const Text('Profile details unavailable'),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                const Divider(color: Color(0xFFE2E9E5), height: 1),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showLogoutConfirmation(context);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDECEC),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.logout,
                            color: Color(0xFFD14343),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Text(
                            'Log out',
                            style: TextStyle(
                              color: Color(0xFFD14343),
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: Color(0xFF718078),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _performLogout(BuildContext context) async {
    try {
      await _authService.logout();
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }

    if (!context.mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _profile,
    builder: (context, snapshot) => GestureDetector(
      onTap: () => _openProfileMenu(context),
      child: _avatar(snapshot.data, widget.radius),
    ),
  );
}
