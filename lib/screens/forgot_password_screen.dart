// lib/screens/forgot_password_screen.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/app_notice.dart';

/// Forgot Password screen.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isLoading = false;

  static const Color _teal = Color(0xFF1F7F74);
  static const Color _body = Color(0xFF667573);
  static const Color _label = Color(0xFF1A1A1A);
  static const Color _page = Color(0xFFF6FAF9);
  static const Color _halo = Color(0xFFE5F3F0);
  static const Color _info = Color(0xFFE4F3F0);
  static const Color _fieldLine = Color(0xFFD5D9DD);

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Email is required';
    final emailRegex = RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$');
    if (!emailRegex.hasMatch(email)) return 'Enter a valid email';
    return null;
  }

  Future<void> _handleSendReset() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final error = await context.read<AuthProvider>().sendPasswordReset(
      _emailController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error != null) {
      _showMessage(error, AppNoticeType.error);
      return;
    }

    _showMessage(
      'Reset link sent! Please check your email.',
      AppNoticeType.success,
    );
    Navigator.pop(context); // back to Login
  }

  void _showMessage(String text, AppNoticeType type) {
    AppNotice.show(context, text, type: type);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _page,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -132,
            right: -130,
            child: _BackgroundCircle(size: 302, color: _halo),
          ),
          SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scale = (constraints.maxWidth / 390)
                    .clamp(.82, 1.0)
                    .toDouble();
                final heroTop = (constraints.maxHeight * .132)
                    .clamp(72.0, 108.0)
                    .toDouble();
                final horizontalPadding = (constraints.maxWidth * .072)
                    .clamp(24.0, 49.0)
                    .toDouble();

                return Stack(
                  children: [
                    Positioned.fill(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: IntrinsicHeight(
                            child: Form(
                              key: _formKey,
                              child: Column(
                                children: [
                                  SizedBox(height: heroTop),
                                  _HeroArtwork(scale: scale),
                                  SizedBox(height: 32 * scale),
                                  Text(
                                    'Forgot password?',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _label,
                                      fontSize: 32 * scale,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                    ),
                                  ),
                                  SizedBox(height: 10 * scale),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 30 * scale,
                                    ),
                                    child: Text(
                                      'Enter the email linked to your account and\n'
                                      'we’ll email you a reset link.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _body,
                                        fontSize: 15 * scale,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 34 * scale),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: horizontalPadding,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const Text(
                                          'Email address',
                                          style: TextStyle(
                                            color: _label,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        TextFormField(
                                          key: const Key(
                                            'forgot-password-email',
                                          ),
                                          controller: _emailController,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.done,
                                          onFieldSubmitted: (_) =>
                                              _handleSendReset(),
                                          validator: _validateEmail,
                                          style: const TextStyle(
                                            color: _label,
                                            fontSize: 14,
                                          ),
                                          decoration: InputDecoration(
                                            isDense: true,
                                            hintText: 'you@example.com',
                                            hintStyle: const TextStyle(
                                              color: _body,
                                              fontSize: 14,
                                            ),
                                            prefixIcon: const Icon(
                                              Icons.mail_outline_rounded,
                                              color: _teal,
                                              size: 18,
                                            ),
                                            prefixIconConstraints:
                                                const BoxConstraints(
                                                  minWidth: 40,
                                                ),
                                            constraints: const BoxConstraints(
                                              minHeight: 54,
                                            ),
                                            filled: true,
                                            fillColor: Colors.white,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 18,
                                                ),
                                            helperText: ' ',
                                            helperStyle: const TextStyle(
                                              fontSize: 11,
                                              height: 1.2,
                                            ),
                                            errorStyle: TextStyle(
                                              fontSize: 11,
                                              height: 1.2,
                                              color: Colors.red.shade700,
                                            ),
                                            errorMaxLines: 1,
                                            helperMaxLines: 1,
                                            enabledBorder: _emailBorder(
                                              _fieldLine,
                                            ),
                                            focusedBorder: _emailBorder(
                                              _teal,
                                              1.5,
                                            ),
                                            errorBorder: _emailBorder(
                                              Colors.red.shade700,
                                            ),
                                            focusedErrorBorder: _emailBorder(
                                              Colors.red.shade700,
                                              1.5,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 20),
                                        SizedBox(
                                          height: 54,
                                          child: FilledButton(
                                            key: const Key(
                                              'forgot-password-send-button',
                                            ),
                                            onPressed: _isLoading
                                                ? null
                                                : _handleSendReset,
                                            style: FilledButton.styleFrom(
                                              backgroundColor: _teal,
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 16,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                            child: _isLoading
                                                ? const SizedBox(
                                                    width: 18,
                                                    height: 18,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: Colors.white,
                                                        ),
                                                  )
                                                : const Center(
                                                    child: Text(
                                                      'Send reset link',
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: 20 * scale),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: horizontalPadding,
                                    ),
                                    child: Container(
                                      key: const Key(
                                        'forgot-password-security-note',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 17,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _info,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: const Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.verified_user_outlined,
                                            color: _teal,
                                            size: 15,
                                          ),
                                          SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              'Use the email linked to your account. '
                                              'The link expires soon for your security.',
                                              style: TextStyle(
                                                color: _body,
                                                fontSize: 12.5,
                                                height: 1.4,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 16,
                                      bottom: 24,
                                    ),
                                    child: Wrap(
                                      alignment: WrapAlignment.center,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        const Text(
                                          'Remembered it? ',
                                          style: TextStyle(
                                            color: _body,
                                            fontSize: 14,
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: () => Navigator.pop(context),
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: 4,
                                            ),
                                            child: Text(
                                              'Back to sign in',
                                              style: TextStyle(
                                                color: _label,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 32,
                      left: 24,
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 48,
                          height: 48,
                        ),
                        icon: const Icon(Icons.arrow_back, color: _label),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static OutlineInputBorder _emailBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: color, width: width),
      );
}

class _HeroArtwork extends StatelessWidget {
  const _HeroArtwork({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) => Container(
    width: 148 * scale,
    height: 148 * scale,
    decoration: const BoxDecoration(
      color: _ForgotPasswordScreenState._halo,
      shape: BoxShape.circle,
    ),
    alignment: Alignment.center,
    child: Container(
      width: 76 * scale,
      height: 76 * scale,
      decoration: BoxDecoration(
        color: _ForgotPasswordScreenState._teal,
        borderRadius: BorderRadius.circular(20 * scale),
      ),
      alignment: Alignment.center,
      child: Transform.rotate(
        angle: -math.pi / 4,
        child: Icon(Icons.send_outlined, color: Colors.white, size: 36 * scale),
      ),
    ),
  );
}

class _BackgroundCircle extends StatelessWidget {
  const _BackgroundCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
