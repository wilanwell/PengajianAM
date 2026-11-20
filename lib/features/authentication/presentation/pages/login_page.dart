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

  Future<void> _requestConfirmationEmail() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text;
    ref.read(loginControllerProvider.notifier).emailChanged(email);
    await _resendConfirmationEmail(email: email);
  }

  Future<void> _resendConfirmationEmail({String? email}) async {
    await ref
        .read(loginControllerProvider.notifier)
        .resendConfirmationEmail(email: email);
    if (!mounted) return;
    final state = ref.read(loginControllerProvider);
    if (state.resendMessage != null) {
      await _showConfirmationFeedback(state);
    }
  }

  Future<void> _showConfirmationFeedback(LoginState state) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          state.resendStatus == ConfirmationResendStatus.sent
              ? 'Semak e-mel anda'
              : 'E-mel pengesahan',
        ),
        content: SingleChildScrollView(child: Text(state.resendMessage!)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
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

  Future<void> _enterGuestMode() async {
    setState(() => _isCompletingLogin = true);
    try {
      await ref.read(guestModeProvider.notifier).enter();
      ref
          .read(appAuthenticatedSessionControllerProvider.notifier)
          .prepareGuestSession();
      if (mounted) context.goNamed(RouteNames.home);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mod tetamu tidak dapat dibuka. Sila cuba semula.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCompletingLogin = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loginState = ref.watch(loginControllerProvider);
    final loginController = ref.read(loginControllerProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final busy = loginState.isLoading || _isCompletingLogin;
    final hasError =
        loginState.status == LoginStatus.failure &&
        loginState.errorMessage != null;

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
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Everything must fit on one screen. Small phones, a callback
              // notice or a sign-in error switch to a compact layout: the
              // logo moves beside the title and secondary text shortens.
              final compact =
                  constraints.maxHeight < 720 ||
                  widget.notice != null ||
                  hasError;
              final gap = compact ? AppSpacing.xs : AppSpacing.sm;

              return Center(
                // Scrolling remains only as a fallback, e.g. when the
                // keyboard is open on a short screen.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: AutofillGroup(
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!compact) ...[
                              const _BrandLogo(height: 112),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Belajar dengan fokus, skor dengan yakin.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            Container(
                              padding: EdgeInsets.all(
                                compact ? AppSpacing.sm : AppSpacing.md,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: AppRadius.extraLarge,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _Heading(compact: compact),
                                  SizedBox(height: gap),
                                  if (widget.notice != null) ...[
                                    _MessageBox(
                                      message: widget.notice!,
                                      icon: Icons.info_outline_rounded,
                                      foreground: AppColors.primary,
                                      background: AppColors.softBlue,
                                    ),
                                    SizedBox(height: gap),
                                  ],
                                  AppTextField(
                                    controller: _emailController,
                                    label: 'E-mel',
                                    hint: 'Masukkan e-mel anda',
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.email],
                                    enabled: !busy,
                                    prefixIcon: const Icon(
                                      Icons.email_outlined,
                                    ),
                                    validator: AuthValidators.email,
                                    onChanged: loginController.emailChanged,
                                  ),
                                  SizedBox(height: gap),
                                  AppTextField(
                                    controller: _passwordController,
                                    label: 'Kata laluan',
                                    hint: 'Masukkan kata laluan anda',
                                    textInputAction: TextInputAction.done,
                                    autofillHints: const [
                                      AutofillHints.password,
                                    ],
                                    enabled: !busy,
                                    obscureText: !loginState.isPasswordVisible,
                                    prefixIcon: const Icon(
                                      Icons.lock_outline_rounded,
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: loginState.isPasswordVisible
                                          ? 'Sembunyikan kata laluan'
                                          : 'Paparkan kata laluan',
                                      onPressed: busy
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
                                      if (!busy) _submit();
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  _HelpLinks(
                                    // Always reachable: an expired link or a
                                    // mistyped password must not leave a
                                    // learner without a new confirmation.
                                    showConfirmation:
                                        !loginState.needsEmailConfirmation,
                                    sending:
                                        loginState.resendStatus ==
                                        ConfirmationResendStatus.sending,
                                    enabled: !busy,
                                    onRequestConfirmation:
                                        _requestConfirmationEmail,
                                    onForgotPassword: () {
                                      context.pushNamed(
                                        RouteNames.forgotPassword,
                                        queryParameters: {
                                          'email': _emailController.text.trim(),
                                        },
                                      );
                                    },
                                  ),
                                  // Keep the help links clearly apart from
                                  // the primary action.
                                  const SizedBox(height: AppSpacing.md),
                                  if (hasError) ...[
                                    _MessageBox(
                                      message: loginState.errorMessage!,
                                      icon: Icons.error_outline_rounded,
                                      foreground: AppColors.error,
                                      background: AppColors.errorBackground,
                                      action: loginState.needsEmailConfirmation
                                          ? TextButton.icon(
                                              key: const Key(
                                                'login-resend-confirmation',
                                              ),
                                              style: _compactTextButton(
                                                textTheme,
                                              ),
                                              onPressed:
                                                  loginState.resendStatus ==
                                                      ConfirmationResendStatus
                                                          .sending
                                                  ? null
                                                  : _resendConfirmationEmail,
                                              icon: const Icon(
                                                Icons
                                                    .mark_email_unread_outlined,
                                                size: 18,
                                              ),
                                              label: Text(
                                                loginState.resendStatus ==
                                                        ConfirmationResendStatus
                                                            .sending
                                                    ? 'Menghantar…'
                                                    : 'Hantar semula e-mel '
                                                          'pengesahan',
                                              ),
                                            )
                                          : null,
                                    ),
                                    SizedBox(height: gap),
                                  ],
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size.fromHeight(48),
                                    ),
                                    onPressed: busy ? null : _submit,
                                    child: busy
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
                                  const SizedBox(height: AppSpacing.xs),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(48),
                                    ),
                                    onPressed: busy
                                        ? null
                                        : () {
                                            loginController.reset();
                                            context.pushNamed(
                                              RouteNames.register,
                                            );
                                          },
                                    icon: const Icon(
                                      Icons.person_add_alt_1_outlined,
                                    ),
                                    label: const Text('Daftar Akaun'),
                                  ),
                                  SizedBox(
                                    height: compact ? 0 : AppSpacing.xxs,
                                  ),
                                  TextButton.icon(
                                    style: compact
                                        ? TextButton.styleFrom(
                                            minimumSize: const Size(0, 40),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          )
                                        : null,
                                    onPressed: busy ? null : _enterGuestMode,
                                    icon: const Icon(Icons.explore_outlined),
                                    label: const Text('Cuba tanpa akaun'),
                                  ),
                                  Text(
                                    compact
                                        ? 'Kemajuan tetamu disimpan pada '
                                              'telefon ini.'
                                        : 'Kemajuan tetamu disimpan pada '
                                              'telefon ini. Daftar kemudian '
                                              'untuk memindahkannya ke akaun.',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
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
              );
            },
          ),
        ),
      ),
    );
  }
}

ButtonStyle _compactTextButton(TextTheme textTheme) {
  return TextButton.styleFrom(
    alignment: Alignment.centerLeft,
    padding: EdgeInsets.zero,
    minimumSize: const Size(0, 32),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textStyle: textTheme.titleSmall,
  );
}

class _BrandLogo extends StatelessWidget {
  const _BrandLogo({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Logo Pengajian AM STPM Objektif',
      child: Image.asset(
        'assets/branding/app_logo_full.png',
        height: height,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (context, error, stackTrace) {
          return Align(
            child: Container(
              width: height,
              height: height,
              decoration: const BoxDecoration(
                color: AppColors.softBlue,
                borderRadius: AppRadius.extraLarge,
              ),
              child: Icon(
                Icons.menu_book_rounded,
                size: height * 0.55,
                color: AppColors.primary,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final subtitle = Text(
      'Log masuk untuk meneruskan pembelajaran.',
      style: textTheme.bodyMedium?.copyWith(color: AppColors.secondaryText),
    );
    if (!compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Selamat Datang', style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xxs),
          subtitle,
        ],
      );
    }
    return Row(
      children: [
        const _BrandLogo(height: 52),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Selamat Datang', style: textTheme.titleLarge),
              Text(
                'Log masuk untuk terus belajar.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({
    required this.message,
    required this.icon,
    required this.foreground,
    required this.background,
    this.action,
  });

  final String message;
  final IconData icon;
  final Color foreground;
  final Color background;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.xs,
          AppSpacing.sm,
          AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppRadius.medium,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 18, color: foreground),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    style: textTheme.bodySmall?.copyWith(
                      color: foreground,
                      height: 1.35,
                    ),
                  ),
                  ?action,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HelpLinks extends StatelessWidget {
  const _HelpLinks({
    required this.showConfirmation,
    required this.sending,
    required this.enabled,
    required this.onRequestConfirmation,
    required this.onForgotPassword,
  });

  final bool showConfirmation;
  final bool sending;
  final bool enabled;
  final VoidCallback onRequestConfirmation;
  final VoidCallback onForgotPassword;

  @override
  Widget build(BuildContext context) {
    final style = _compactTextButton(Theme.of(context).textTheme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showConfirmation)
          TextButton(
            key: const Key('login-request-confirmation'),
            style: style,
            onPressed: !enabled || sending ? null : onRequestConfirmation,
            child: Text(
              sending ? 'Menghantar…' : 'Tidak terima e-mel pengesahan?',
            ),
          ),
        TextButton(
          style: style,
          onPressed: enabled ? onForgotPassword : null,
          child: const Text('Lupa kata laluan?'),
        ),
      ],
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
