import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/features/shared/authentication/presentation/auth_provider.dart';

final profileNameProvider = StateProvider<String>((ref) => "Admin Operator");
final profileEmailProvider = StateProvider<String>((ref) => "admin@vanet.com");
final profileAvatarProvider = StateProvider<int>((ref) => 0);
final profileCustomImageProvider = StateProvider<Uint8List?>((ref) => null);

class AvatarOption {
  final IconData icon;
  final Color bgColor;
  final Color iconColor;
  final String label;

  const AvatarOption({
    required this.icon,
    required this.bgColor,
    required this.iconColor,
    required this.label,
  });
}

final kAvatarOptions = [
  const AvatarOption(
    icon: Icons.person_rounded,
    bgColor: Color(0xFFEFF6FF),
    iconColor: Color(0xFF2563EB),
    label: 'Standard Profile',
  ),
  const AvatarOption(
    icon: Icons.shield_rounded,
    bgColor: Color(0xFFFEF2F2),
    iconColor: Color(0xFFDC2626),
    label: 'Security Officer',
  ),
  const AvatarOption(
    icon: Icons.local_police_rounded,
    bgColor: Color(0xFFF0FDF4),
    iconColor: Color(0xFF16A34A),
    label: 'Traffic Inspector',
  ),
  const AvatarOption(
    icon: Icons.engineering_rounded,
    bgColor: Color(0xFFFFFBEB),
    iconColor: Color(0xFFD97706),
    label: 'Fleet Engineer',
  ),
  const AvatarOption(
    icon: Icons.psychology_rounded,
    bgColor: Color(0xFFFAF5FF),
    iconColor: Color(0xFF9333EA),
    label: 'AI Researcher',
  ),
  const AvatarOption(
    icon: Icons.support_agent_rounded,
    bgColor: Color(0xFFECFEFF),
    iconColor: Color(0xFF0891B2),
    label: 'RSU Dispatcher',
  ),
];

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final bool isAdmin = (authState.role?.toLowerCase() == 'admin') ||
        (authState.email?.startsWith('admin') ?? false);
    final String email = authState.email ??
        (isAdmin ? ref.watch(profileEmailProvider) : 'driver@vanet.com');
    final String storedName = ref.watch(profileNameProvider);
    final String name = isAdmin
        ? "Admin Operator"
        : (storedName == "Admin Operator" ? "Vehicle Driver" : storedName);
    final String roleLabel =
        isAdmin ? 'System Administrator' : 'Connected Vehicle Driver';
    final int avatarIndex = ref.watch(profileAvatarProvider).clamp(0, kAvatarOptions.length - 1);
    final avatar = kAvatarOptions[avatarIndex];
    final customImage = ref.watch(profileCustomImageProvider);

    return Scaffold(
      backgroundColor: AppTheme.secondarySurface,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: Text(
          'Profile',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppTheme.primary,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 🔹 Clean Minimal Profile Card
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.border),
                  boxShadow: const [
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.03),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Circular Avatar
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: avatar.bgColor,
                        border: Border.all(
                          color: avatar.iconColor.withOpacity(0.35),
                          width: 2.5,
                        ),
                      ),
                      child: ClipOval(
                        child: customImage != null
                            ? Image.memory(
                                customImage,
                                width: 80,
                                height: 80,
                                fit: BoxFit.cover,
                              )
                            : Center(
                                child: Icon(
                                  avatar.icon,
                                  size: 44,
                                  color: avatar.iconColor,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // User Name
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Email Address
                    Text(
                      email,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Role Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        roleLabel,
                        style: GoogleFonts.outfit(
                          color: AppTheme.primary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 🔹 Compact Non-Elongated Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      elevation: 0,
                    ),
                    onPressed: () => context.push('/profile/edit'),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: Text(
                      'Edit Profile',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppTheme.error, width: 1.2),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.logout_rounded, color: AppTheme.error, size: 17),
                    onPressed: () {
                      ref.read(authProvider.notifier).logout();
                      context.go('/login');
                    },
                    label: Text(
                      'Log Out',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: AppTheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
