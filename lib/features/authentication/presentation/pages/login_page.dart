import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/session/app_authenticated_session_controller.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/errors/error_reporter.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../guest/presentation/guest_providers.dart';
import '../../domain/validators/auth_validators.dart';
import '../controllers/auth_session_controller.dart';
import '../controllers/login_controller.dart';
import '../controllers/login_state.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({this.notice, super.key});

  final String? notice;

  @override
  ConsumerState<LoginPage> createState() {
    return _LoginPageState();
  }
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isCompletingLogin = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();

    final formState = _formKey.currentState;

    if (formState == null || !formState.validate()) {
      return;
    }

    // Validation reads the visible field text, so sign in with exactly that
    // text. Autofill and some keyboards fill a field without onChanged, which
    // used to validate a visible email yet send an empty one.
    final controller = ref.read(loginControllerProvider.notifier)
      ..emailChanged(_emailController.text)
      ..passwordChanged(_passwordController.text);
    controller.login();
  }

  void _requestConfirmationEmail() {
    FocusScope.of(context).unfocus();
    final email = _emailController.text;
    ref.read(loginControllerProvider.notifier)
      ..emailChanged(email)
      ..resendConfirmationEmail(email: email);
  }

  Future<void> _completeLogin() async {
    if (_isCompletingLogin || !mounted) {
      return;
    }

    setState(() {
      _isCompletingLogin = true;
    });

    try {
      if (ref.read(guestModeProvider)) {
        final id = ref.read(authSessionControllerProvider).session.userId;
        if (id != null) {
          await ref.read(guestLearningStoreProvider).bindToAccount(id);
        }
      }
      final errorMessage = await ref
          .read(appAuthenticatedSessionControllerProvider.notifier)
          .prepareAuthenticatedSession();

      if (!mounted) {
        return;
      }

      if (errorMessage != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(errorMessage)));

        return;
      }

      context.goNamed(RouteNames.home);
    } finally {
      if (mounted) {
        setState(() {
          _isCompletingLogin = false;
        });
      } else {
        _isCompletingLogin = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loginState = ref.watch(loginControllerProvider);

    final loginController = ref.read(loginControllerProvider.notifier);

    final textTheme = Theme.of(context).textTheme;

    final screenHeight = MediaQuery.sizeOf(context).height;

    final logoHeight = screenHeight < 700 ? 150.0 : 190.0;

    ref.listen<LoginState>(loginControllerProvider, (previous, next) {
      final becameSuccessful =
          previous?.status != LoginStatus.success &&
          next.status == LoginStatus.success;

      if (becameSuccessful) {
        unawaited(_completeLogin());
      }
    });

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayOnLight,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: AppSpacing.screenPadding,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AutofillGroup(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          image: true,
                          label: 'Logo Pengajian AM STPM Objektif',
                          child: Image.asset(
                            'assets/branding/app_logo_full.png',
                            height: logoHeight,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                            errorBuilder: (context, error, stackTrace) {
                              return Align(
                                child: Container(
                                  width: 96,
                                  height: 96,
                                  decoration: const BoxDecoration(
                                    color: AppColors.softBlue,
                                    borderRadius: AppRadius.extraLarge,
                                  ),
                                  child: const Icon(
                                    Icons.menu_book_rounded,
                                    size: 52,
                                    color: AppColors.primary,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Belajar dengan fokus, '
                          'skor dengan yakin.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        if (widget.notice != null) ...[
                          Semantics(
                            liveRegion: true,
                            child: Container(
                              padding: AppSpacing.cardPadding,
                              decoration: const BoxDecoration(
                                color: AppColors.softBlue,
                                borderRadius: AppRadius.medium,
                              ),
                              child: Text(
                                widget.notice!,
                                style: textTheme.bodyMedium,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        Container(
                          padding: AppSpacing.largeCardPadding,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: AppRadius.extraLarge,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Selamat Datang',
                                style: textTheme.headlineSmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Log masuk untuk '
                                'meneruskan pembelajaran '
                                'anda.',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              AppTextField(
                                controller: _emailController,
                                label: 'E-mel',
                                hint: 'Masukkan e-mel anda',
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.email],
                                enabled:
                                    !loginState.isLoading &&
                                    !_isCompletingLogin,
                                prefixIcon: const Icon(Icons.email_outlined),
                                validator: AuthValidators.email,
                                onChanged: loginController.emailChanged,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                controller: _passwordController,
                                label: 'Kata laluan',
                                hint: 'Masukkan kata laluan anda',
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                enabled:
                                    !loginState.isLoading &&
                                    !_isCompletingLogin,
                                obscureText: !loginState.isPasswordVisible,
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: loginState.isPasswordVisible
                                      ? 'Sembunyikan kata laluan'
                                      : 'Paparkan kata laluan',
                                  onPressed:
                                      loginState.isLoading || _isCompletingLogin
                                      ? null
                                      : loginController
                                            .togglePasswordVisibility,
                                  icon: Icon(
                                    loginState.isPasswordVisible
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                  ),
                                ),
                                validator: AuthValidators.password,
                                onChanged: loginController.passwordChanged,
                                onFieldSubmitted: (_) {
                                  if (!loginState.isLoading &&
                                      !_isCompletingLogin) {
                                    _submit();
                                  }
                                },
                              ),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  // Always reachable: an expired link or a
                                  // mistyped password must not leave a learner
                                  // without a way to get a new confirmation.
                                  if (!loginState.needsEmailConfirmation)
                                    TextButton(
                                      key: const Key(
                                        'login-request-confirmation',
                                      ),
                                      onPressed:
                                          loginState.isLoading ||
                                              _isCompletingLogin ||
                                              loginState.resendStatus ==
                                                  ConfirmationResendStatus
                                                      .sending
                                          ? null
                                          : _requestConfirmationEmail,
                                      child: Text(
                                        loginState.resendStatus ==
                                                ConfirmationResendStatus.sending
                                            ? 'Menghantar…'
                                            : 'Tidak terima e-mel pengesahan?',
                                      ),
                                    ),
                                  TextButton(
                                    onPressed:
                                        loginState.isLoading ||
                                            _isCompletingLogin
                                        ? null
                                        : () {
                                            context.pushNamed(
                                              RouteNames.forgotPassword,
                                              queryParameters: {
                                                'email': _emailController.text
                                                    .trim(),
                                              },
                                            );
                                          },
                                    child: const Text('Lupa kata laluan?'),
                                  ),
                                ],
                              ),
                              if (loginState.status == LoginStatus.failure &&
                                  loginState.errorMessage != null) ...[
                                Container(
                                  padding: AppSpacing.cardPadding,
                                  decoration: const BoxDecoration(
                                    color: AppColors.errorBackground,
                                    borderRadius: AppRadius.medium,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        color: AppColors.error,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          loginState.errorMessage!,
                                          style: textTheme.bodyMedium?.copyWith(
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (loginState.needsEmailConfirmation) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      key: const Key(
                                        'login-resend-confirmation',
                                      ),
                                      onPressed:
                                          loginState.resendStatus ==
                                              ConfirmationResendStatus.sending
                                          ? null
                                          : loginController
                                                .resendConfirmationEmail,
                                      icon: const Icon(
                                        Icons.mark_email_unread_outlined,
                                      ),
                                      label: Text(
                                        loginState.resendStatus ==
                                                ConfirmationResendStatus.sending
                                            ? 'Menghantar…'
                                            : 'Hantar semula e-mel pengesahan',
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.md),
                              ],
                              if (loginState.resendMessage != null) ...[
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    loginState.resendMessage!,
                                    key: const Key('login-resend-message'),
                                    style: textTheme.bodyMedium?.copyWith(
                                      color:
                                          loginState.resendStatus ==
                                              ConfirmationResendStatus.sent
                                          ? AppColors.success
                                          : AppColors.error,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              FilledButton(
                                onPressed:
                                    loginState.isLoading || _isCompletingLogin
                                    ? null
                                    : _submit,
                                child:
                                    loginState.isLoading || _isCompletingLogin
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.textOnPrimary,
                                        ),
                                      )
                                    : const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.login_rounded),
                                          SizedBox(width: AppSpacing.xs),
                                          Text('Log Masuk'),
                                        ],
                                      ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              OutlinedButton.icon(
                                onPressed:
                                    loginState.isLoading || _isCompletingLogin
                                    ? null
                                    : () {
                                        loginController.reset();

                                        context.pushNamed(RouteNames.register);
                                      },
                                icon: const Icon(
                                  Icons.person_add_alt_1_outlined,
                                ),
                                label: const Text('Daftar Akaun'),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              TextButton.icon(
                                onPressed:
                                    loginState.isLoading || _isCompletingLogin
                                    ? null
                                    : () async {
                                        setState(
                                          () => _isCompletingLogin = true,
                                        );
                                        try {
                                          await ref
                                              .read(guestModeProvider.notifier)
                                              .enter();
                                          ref
                                              .read(
                                                appAuthenticatedSessionControllerProvider
                                                    .notifier,
                                              )
                                              .prepareGuestSession();
                                          if (context.mounted) {
                                            context.goNamed(RouteNames.home);
                                          }
                                        } catch (error, stackTrace) {
                                          reportError(error, stackTrace);
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Mod tetamu tidak dapat dibuka. Sila cuba semula.',
                                                ),
                                              ),
                                            );
                                          }
                                        } finally {
                                          if (mounted) {
                                            setState(
                                              () => _isCompletingLogin = false,
                                            );
                                          }
                                        }
                                      },
                                icon: const Icon(Icons.explore_outlined),
                                label: const Text('Cuba tanpa akaun'),
                              ),
                              Text(
                                'Kemajuan tetamu disimpan pada telefon ini. Daftar kemudian untuk memindahkannya ke akaun.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _LegalAgreementText(
                          onOpenTerms: () {
                            context.pushNamed(RouteNames.termsOfUse);
                          },
                          onOpenPrivacy: () {
                            context.pushNamed(RouteNames.privacyPolicy);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegalAgreementText extends StatelessWidget {
  const _LegalAgreementText({
    required this.onOpenTerms,
    required this.onOpenPrivacy,
  });

  final VoidCallback onOpenTerms;
  final VoidCallback onOpenPrivacy;

  @override
  Widget build(BuildContext context) {
    final normalStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: AppColors.secondaryText,
      height: 1.4,
    );

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Dengan meneruskan, anda '
          'bersetuju dengan ',
          style: normalStyle,
          textAlign: TextAlign.center,
        ),
        _InlineLegalLink(label: 'Terma Penggunaan', onTap: onOpenTerms),
        Text(' dan ', style: normalStyle),
        _InlineLegalLink(label: 'Dasar Privasi', onTap: onOpenPrivacy),
        Text('.', style: normalStyle),
      ],
    );
  }
}

class _InlineLegalLink extends StatelessWidget {
  const _InlineLegalLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        foregroundColor: AppColors.actionBlue,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.actionBlue,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.underline,
          decorationColor: AppColors.actionBlue,
        ),
      ),
    );
  }
}
