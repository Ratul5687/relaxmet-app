import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../widgets/app_ui.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: context.read<AppState>().displayName);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save(AppState state) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _error = null);
    final result = await state.updateProfile(name: _name.text);
    if (!mounted) return;
    if (result != null) {
      setState(() {
        _error = context.trRead(
          'নাম সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।',
          'The name could not be saved. Please try again.',
        );
      });
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            context.trRead('প্রোফাইল আপডেট হয়েছে', 'Profile updated'),
          ),
        ),
      );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('প্রোফাইল সম্পাদনা', 'Edit profile')),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    InitialAvatar(name: state.displayName, size: 96),
                    Positioned(
                      right: -3,
                      bottom: -3,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.cyan,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.midnight,
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.cyan.withValues(alpha: 0.18),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.edit_rounded,
                          size: 15,
                          color: AppColors.midnight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              GlassPanel(
                padding: const EdgeInsets.all(19),
                radius: 24,
                child: Column(
                  children: [
                    Form(
                      key: _formKey,
                      child: TextFormField(
                        key: const Key('edit-profile-name'),
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _save(state),
                        decoration: InputDecoration(
                          labelText: context.tr(
                            'প্রদর্শিত নাম',
                            'Display name',
                          ),
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                        ),
                        validator: (value) => (value?.trim().length ?? 0) < 2
                            ? context.trRead(
                                'কমপক্ষে ২ অক্ষরের নাম লিখুন।',
                                'Enter at least 2 characters.',
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.navySoft.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.lavender.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.alternate_email_rounded,
                            color: AppColors.lavender,
                            size: 20,
                          ),
                        ),
                        title: Text(context.tr('ইমেইল', 'Email')),
                        subtitle: Text(state.email ?? '—'),
                        trailing: const Icon(
                          Icons.lock_outline_rounded,
                          size: 18,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  context.tr(
                    'ইমেইল পরিবর্তন করতে অ্যাকাউন্ট মুছে নতুন করে তৈরি করতে হবে। এটি একটি ডিভাইস-শুধু অ্যাকাউন্ট।',
                    'Changing the email requires deleting and recreating the account. This is a device-only account.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(height: 1.55),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                GlassPanel(
                  padding: const EdgeInsets.all(14),
                  radius: 17,
                  color: AppColors.coral.withValues(alpha: 0.06),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 19,
                        color: AppColors.coral,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: AppColors.coral,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 26),
              GradientButton(
                key: const Key('edit-profile-save'),
                onPressed: state.busy ? null : () => _save(state),
                child: state.busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: AppColors.muted,
                        ),
                      )
                    : Text(context.tr('সংরক্ষণ করুন', 'Save changes')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
