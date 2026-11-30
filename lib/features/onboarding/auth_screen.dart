import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/config/firebase_runtime_config.dart';
import '../../core/services/state_service.dart';
import '../../core/services/workspace_service.dart';
import '../../shared/components/margin_ui.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

class AuthScreen extends StatefulWidget {
  final VoidCallback onAuthenticated;
  final VoidCallback? onContinueWithoutAccount;

  const AuthScreen({
    super.key,
    required this.onAuthenticated,
    this.onContinueWithoutAccount,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = true;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _notice;

  bool get _accountsAvailable => FirebaseRuntimeConfig.isFirebaseReady;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address does not look right.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
        return 'No account was found for that email.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'That email and password do not match.';
      case 'email-already-in-use':
        return 'An account already exists for that email. Try signing in.';
      case 'weak-password':
        return 'Choose a stronger password, at least 8 characters.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a moment and try again.';
      case 'network-request-failed':
        return 'No connection. Your local data still works offline.';
      default:
        return e.message ?? 'The account could not be created or opened.';
    }
  }

  Future<void> _submit() async {
    if (!_accountsAvailable) return;
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final workspace = WorkspaceService.instance;
      if (_register) {
        await workspace.registerWithEmail(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
        );
      } else {
        await workspace.signInWithEmail(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
      StateService.instance.userName = workspace.currentUserName;
      StateService.instance.userEmail = workspace.currentUserEmail;
      if (mounted) widget.onAuthenticated();
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _friendlyAuthError(e));
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Accounts are not reachable right now. You can keep working offline on this device.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    if (!_accountsAvailable) return;
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _error = 'Enter your email first, then choose password recovery.';
        _notice = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      setState(() {
        _notice =
            'If an account exists for $email, a reset link has been sent. Check your inbox.';
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyAuthError(e));
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'The reset email could not be sent right now.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MarginColors.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _register ? 'Create an account' : 'Sign in',
                      style: MarginTypography.displaySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _register
                          ? 'An account is only needed for cloud sync and shared workspaces. Everything works offline without one.'
                          : 'Sign in to reach shared workspaces and synced data.',
                      style: MarginTypography.bodySmall,
                    ),
                    const SizedBox(height: 22),
                    if (!_accountsAvailable) ...[
                      const MarginNotice(
                        message:
                            'Accounts are not configured in this build. You can keep using MARGIN offline; nothing here will be created or sent.',
                        tone: MarginNoticeTone.info,
                      ),
                      const SizedBox(height: 18),
                    ],
                    if (_register) ...[
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Name',
                          hintText: 'How should MARGIN address you?',
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter a name.'
                                : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.isEmpty) return 'Enter your email.';
                        if (!text.contains('@') || !text.contains('.')) {
                          return 'Enter a valid email address.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: [
                        _register
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      decoration: InputDecoration(
                        labelText: 'Password',
                        helperText: _register
                            ? 'At least 8 characters.'
                            : null,
                        suffixIcon: IconButton(
                          tooltip: _obscure
                              ? 'Show password'
                              : 'Hide password',
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Enter your password.';
                        }
                        if (_register && value.length < 8) {
                          return 'Use at least 8 characters.';
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _busy ? null : _submit(),
                    ),
                    if (!_register)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _busy || !_accountsAvailable
                              ? null
                              : _resetPassword,
                          child: const Text('Forgot password?'),
                        ),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      MarginNotice(
                        message: _error!,
                        tone: MarginNoticeTone.error,
                        dismissible: true,
                        onDismiss: () => setState(() => _error = null),
                      ),
                    ],
                    if (_notice != null) ...[
                      const SizedBox(height: 12),
                      MarginNotice(
                        message: _notice!,
                        tone: MarginNoticeTone.success,
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy || !_accountsAvailable ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: Text(
                        _busy
                            ? 'Please wait…'
                            : (_register ? 'Create account' : 'Sign in'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _register = !_register;
                              _error = null;
                              _notice = null;
                            }),
                      child: Text(
                        _register
                            ? 'Already have an account? Sign in'
                            : 'New here? Create an account',
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () {
                              WorkspaceService.instance.setLocalProfile(
                                name: 'You',
                              );
                              StateService.instance.userName = 'You';
                              StateService.instance.userEmail = '';
                              if (widget.onContinueWithoutAccount != null) {
                                widget.onContinueWithoutAccount!();
                              } else {
                                widget.onAuthenticated();
                              }
                            },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
                      child: const Text('Continue without an account'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Offline mode keeps everything encrypted on this device. Nothing is shared, and nothing syncs.',
                      textAlign: TextAlign.center,
                      style: MarginTypography.micro,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
