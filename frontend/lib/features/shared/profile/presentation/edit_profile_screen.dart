import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vanet_mobile/core/theme/theme.dart';
import 'package:vanet_mobile/core/utils/image_picker_helper.dart';
import 'package:vanet_mobile/features/shared/authentication/presentation/auth_provider.dart';
import 'package:vanet_mobile/features/shared/profile/presentation/profile_screen.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _emailController;

  @override
  void initState() {
    super.initState();
    final authState = ref.read(authProvider);
    final bool isAdmin = (authState.role?.toLowerCase() == 'admin') ||
        (authState.email?.startsWith('admin') ?? false);
    final storedName = ref.read(profileNameProvider);
    final initialName = isAdmin
        ? storedName
        : (storedName == 'Admin Operator' ? 'Vehicle Driver' : storedName);
    final initialEmail = authState.email ??
        (isAdmin ? ref.read(profileEmailProvider) : 'driver@vanet.com');

    _nameController = TextEditingController(text: initialName);
    _emailController = TextEditingController(text: initialEmail);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(BuildContext context) async {
    final bytes = await pickImageFromGallery();
    if (bytes != null) {
      ref.read(profileCustomImageProvider.notifier).state = bytes;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Profile picture updated from gallery!',
              style: GoogleFonts.outfit(
                  fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            backgroundColor: AppTheme.safe,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _save() {
    final newName = _nameController.text.trim();
    final newEmail = _emailController.text.trim();

    if (newName.isNotEmpty) {
      ref.read(profileNameProvider.notifier).state = newName;
    }
    if (newEmail.isNotEmpty) {
      ref.read(profileEmailProvider.notifier).state = newEmail;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Profile credentials updated successfully!',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppTheme.safe,
      ),
    );

    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final avatarIdx =
        ref.watch(profileAvatarProvider).clamp(0, kAvatarOptions.length - 1);
    final avatar = kAvatarOptions[avatarIdx];
    final customImage = ref.watch(profileCustomImageProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 18, color: AppTheme.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Edit Profile',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppTheme.primary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),

              // 🔹 Profile Picture (Tap to pick directly from gallery)
              Center(
                child: GestureDetector(
                  onTap: () => _pickPhoto(context),
                  child: Stack(
                    children: [
                      Container(
                        width: 105,
                        height: 105,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: avatar.bgColor,
                          border: Border.all(
                            color: avatar.iconColor.withOpacity(0.4),
                            width: 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: avatar.iconColor.withOpacity(0.12),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: customImage != null
                              ? Image.memory(
                                  customImage,
                                  width: 105,
                                  height: 105,
                                  fit: BoxFit.cover,
                                )
                              : Center(
                                  child: Icon(
                                    avatar.icon,
                                    size: 52,
                                    color: avatar.iconColor,
                                  ),
                                ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primary,
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: AppTheme.surface, width: 2),
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            size: 16,
                            color: AppTheme.surface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // 🔹 Form Card Container
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FULL NAME',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nameController,
                      style: GoogleFonts.outfit(
                          color: AppTheme.textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.person_outline_rounded,
                            size: 20, color: AppTheme.primary),
                        hintText: 'Enter name',
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'EMAIL ADDRESS',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: GoogleFonts.outfit(
                          color: AppTheme.textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.alternate_email_rounded,
                            size: 20, color: AppTheme.primary),
                        hintText: 'Enter email address',
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 48),

              // 🔹 Save Changes Button
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  onPressed: _save,
                  child: Text(
                    'SAVE CHANGES',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
