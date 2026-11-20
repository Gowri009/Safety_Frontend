import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../forgot_password/forgot_password_screen.dart';
import '../../home/home_screen.dart';
import '../../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailUserController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  OverlayEntry? _toastEntry;

  @override
  void dispose() {
    _toastEntry?.remove();
    _toastEntry = null;
    _emailUserController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showToast({
    required String title,
    required String message,
    required bool isSuccess,
  }) {
    _toastEntry?.remove();
    _toastEntry = null;

    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (context) => _TopRightToast(
        title: title,
        message: message,
        isSuccess: isSuccess,
        onDismiss: () {
          entry.remove();
          if (_toastEntry == entry) {
            _toastEntry = null;
          }
        },
      ),
    );

    _toastEntry = entry;
    overlay.insert(entry);
  }

  Future<void> _handleSignIn() async {
    final loginIdentifier = _emailUserController.text.trim();
    final password = _passwordController.text;

    if (loginIdentifier.isEmpty) {
      _showToast(
        title: 'Please enter your email or username',
        message: '',
        isSuccess: false,
      );
      return;
    }

    if (loginIdentifier.contains('@') &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(loginIdentifier)) {
      _showToast(
        title: 'Invalid Email Address',
        message: 'Please enter a valid email address (e.g. name@example.com)',
        isSuccess: false,
      );
      return;
    }

    if (password.isEmpty) {
      _showToast(
        title: 'Please enter your password',
        message: '',
        isSuccess: false,
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      http.Response? response;
      final candidates = {
        ApiService.baseUrl,
        ...ApiService.candidateBaseUrls,
      }.toList();

      for (final base in candidates) {
        try {
          final res = await http.post(
            Uri.parse('$base/signin'),
            headers: {
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'loginIdentifier': loginIdentifier,
              'password': password,
            }),
          ).timeout(const Duration(seconds: 25));

          if (res.statusCode == 200 || res.statusCode == 400 || res.statusCode == 401) {
            response = res;
            ApiService.baseUrl = base;
            break;
          }
        } catch (_) {}
      }

      if (response == null) {
        throw Exception('Failed to connect to any backend server');
      }

      if (!mounted) return;

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        final Map<String, dynamic> user = Map<String, dynamic>.from(data['user'] ?? {});
        final token = data['tokens']?['accessToken'] ??
            data['token'] ??
            data['accessToken'] ??
            data['jwt'] ??
            data['data']?['tokens']?['accessToken'] ??
            data['data']?['token'] ??
            data['data']?['accessToken'] ??
            user['token'] ??
            user['accessToken'];
        if (token != null) {
          user['token'] = token.toString();
          ApiService.currentToken = token.toString();
        }
        // Kept so worker screens can renew the short-lived access token.
        final refreshToken = data['tokens']?['refreshToken'] ?? data['data']?['tokens']?['refreshToken'];
        if (refreshToken != null) {
          user['refreshToken'] = refreshToken.toString();
        }
        final username = user['username'] ?? user['email'] ?? 'User';
        final role = user['roleName'] ?? 'Member';

        _showToast(
          title: 'Welcome, $username!',
          message: 'Signed in successfully as $role',
          isSuccess: true,
        );

        Future.delayed(const Duration(milliseconds: 600), () {
          if (!mounted) return;
          _toastEntry?.remove();
          _toastEntry = null;
          Navigator.pushReplacement(
            context,
            PageRouteBuilder(
              pageBuilder: (context, anim, secAnim) =>
                  HomeScreen(user: user),
              transitionsBuilder: (context, anim, secAnim, child) =>
                  FadeTransition(opacity: anim, child: child),
              transitionDuration: const Duration(milliseconds: 250),
            ),
          );
        });
      } else {
        final errorMsg = data['error'] ?? data['message'] ?? 'Invalid credentials';
        _showToast(
          title: errorMsg.toString(),
          message: '',
          isSuccess: false,
        );
      }
    } catch (e) {
      if (!mounted) return;
      _showToast(
        title: 'Cannot reach server ${ApiService.baseUrl}. Check the backend is running and the phone is on the same Wi-Fi.',
        message: '',
        isSuccess: false,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: const Color(0xFF09112A),
        body: Column(
          children: [
            // Top Section (30%)
            Expanded(
              flex: 30,
              child: Container(
                width: double.infinity,
                color: const Color(0xFF09112A),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14.0, right: 24.0, top: 12.0, bottom: 12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Logo & App Name
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 58,
                              height: 58,
                              child: Image.asset(
                                'assets/images/logo.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'iSafety',
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'AI Safety & Permit-to-Work Platform',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF8B9CB5),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // Title
                        Text(
                          'Welcome back',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Bottom Section (70% White Card all the way to screen bottom)
            Expanded(
              flex: 70,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                  ),
                  child: Column(
                    children: [
                      // Scrollable Form Area
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.only(left: 24.0, right: 24.0, top: 40.0, bottom: 24.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Subtitle Text in White Space
                              Text(
                                'Sign in to continue',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF1E293B),
                                  fontSize: 18.5,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Email/Username Label
                              Text(
                                'Email/Username',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF475569),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 9),

                              // Email/Username Input Field
                              _buildInputField(
                                controller: _emailUserController,
                                hintText: 'Enter your email or username',
                                prefixIcon: Icons.alternate_email_rounded,
                              ),
                              const SizedBox(height: 22),

                              // Password Label
                              Text(
                                'Password',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF475569),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 9),

                              // Password Input Field
                              _buildInputField(
                                controller: _passwordController,
                                hintText: 'Enter your password',
                                prefixIcon: Icons.lock_outline_rounded,
                                obscureText: _obscurePassword,
                                suffixIcon: TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 14),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    _obscurePassword ? 'Show' : 'Hide',
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF64748B),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Forgot Password Link
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      PageRouteBuilder(
                                        pageBuilder: (context, animation, secondaryAnimation) =>
                                            const ForgotPasswordScreen(),
                                        transitionDuration: const Duration(milliseconds: 100),
                                        reverseTransitionDuration: const Duration(milliseconds: 100),
                                        transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                          return FadeTransition(
                                            opacity: CurvedAnimation(
                                              parent: animation,
                                              curve: Curves.easeOut,
                                            ),
                                            child: child,
                                          );
                                        },
                                      ),
                                    );
                                  },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    'Forgot password?',
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFFEA7A00),
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 30),

                              // Sign In Button
                              Container(
                                width: double.infinity,
                                height: 54,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFFFA500), Color(0xFFEA7A00)],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x40EA7A00),
                                      blurRadius: 14,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _handleSignIn,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF09112A)),
                                          ),
                                        )
                                      : Text(
                                          'Sign In',
                                          style: GoogleFonts.outfit(
                                            color: const Color(0xFF09112A),
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
    bool obscureText = false,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        style: GoogleFonts.outfit(
          color: const Color(0xFF0F172A),
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
          prefixIcon: Icon(
            prefixIcon,
            color: const Color(0xFF94A3B8),
            size: 21,
          ),
          suffixIcon: suffixIcon,
          hintText: hintText,
          hintStyle: GoogleFonts.outfit(
            color: const Color(0xFF94A3B8),
            fontSize: 14.5,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

/// Custom Right-Side Animated Toast Widget
class _TopRightToast extends StatefulWidget {
  final String title;
  final String message;
  final bool isSuccess;
  final VoidCallback onDismiss;

  const _TopRightToast({
    required this.title,
    required this.message,
    required this.isSuccess,
    required this.onDismiss,
  });

  @override
  State<_TopRightToast> createState() => _TopRightToastState();
}

class _TopRightToastState extends State<_TopRightToast>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(1.15, 0.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );

    _controller.forward();

    // Auto dismiss after 3.5 seconds
    Future.delayed(const Duration(milliseconds: 3500), () {
      if (mounted && !_dismissed) {
        _dismissToast();
      }
    });
  }

  void _dismissToast() {
    if (_dismissed) return;
    _dismissed = true;
    _controller.reverse().then((_) {
      if (mounted) {
        widget.onDismiss();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final accentColor =
        widget.isSuccess ? const Color(0xFF10B981) : const Color(0xFFEF4444);

    return Positioned(
      top: topPadding + 14,
      right: 14,
      child: SlideTransition(
        position: _slideAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.82,
                minWidth: 210,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8.5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.35),
                  width: 1.1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 14,
                    spreadRadius: 1,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      widget.isSuccess
                          ? Icons.check_circle_rounded
                          : Icons.error_rounded,
                      color: accentColor,
                      size: 17,
                    ),
                  ),
                  const SizedBox(width: 8.5),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          style: GoogleFonts.outfit(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        if (widget.message.isNotEmpty) ...[
                          const SizedBox(height: 1.5),
                          Text(
                            widget.message,
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF64748B),
                              height: 1.25,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  GestureDetector(
                    onTap: _dismissToast,
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.close_rounded,
                        size: 15.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
