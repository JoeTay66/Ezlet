import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/models/user_registration_data.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';

class PasswordSetupScreen extends StatefulWidget {
  final UserRegistrationData registrationData;

  const PasswordSetupScreen({
    super.key,
    required this.registrationData,
  });

  @override
  State<PasswordSetupScreen> createState() => _PasswordSetupScreenState();
}

class _PasswordSetupScreenState extends State<PasswordSetupScreen> {
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController = TextEditingController();
  
  bool isLoading = false;
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(
            CupertinoIcons.back,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.getBackgroundGradient(context),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const SizedBox(height: 40),
                        
                        Icon(
                          CupertinoIcons.lock,
                          size: 80,
                          color: AppColors.primaryPink,
                        ),
                        const SizedBox(height: 30),
                        
                        Text(
                          "Create Password",
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: AppColors.getTextPrimaryColor(context),
                          ),
                        ),
                        const SizedBox(height: 15),
                        
                        Text(
                          "Your password should be at least 8 characters with a mix of letters, numbers and symbols",
                          style: TextStyle(
                            fontSize: 16,
                            color: AppColors.getTextSecondaryColor(context),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 40),
                        
                        // Password field
                        _buildPasswordField(
                          controller: passwordController,
                          hintText: "Enter password",
                          obscureText: obscurePassword,
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => obscurePassword = !obscurePassword),
                            icon: Icon(
                              obscurePassword ? Icons.visibility_off : Icons.visibility,
                              color: AppColors.primaryPink,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        
                        // Confirm password field
                        _buildPasswordField(
                          controller: confirmPasswordController,
                          hintText: "Confirm password",
                          obscureText: obscureConfirmPassword,
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => obscureConfirmPassword = !obscureConfirmPassword),
                            icon: Icon(
                              obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                              color: AppColors.primaryPink,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        
                        // Password strength indicator
                        _buildPasswordStrengthIndicator(passwordController.text),
                      ],
                    ),
                  ),
                ),
                
                // Continue button
                Container(
                  width: double.infinity,
                  height: 55,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryPinkGradient,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryPink.withOpacity(0.4),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(30),
                      onTap: isLoading ? null : _continue,
                      child: Center(
                        child: isLoading
                            ? const CircularProgressIndicator(color: Colors.white)
                            : const Text(
                                "Continue",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String hintText,
    required bool obscureText,
    required Widget suffixIcon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.getShadowColor(context),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        onChanged: (value) => setState(() {}), // To update strength indicator
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppColors.getTextPrimaryColor(context),
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: AppColors.getTextSecondaryColor(context).withOpacity(0.7),
          ),
          prefixIcon: Container(
            padding: const EdgeInsets.all(15),
            child: Icon(
              CupertinoIcons.lock,
              color: AppColors.primaryPink,
            ),
          ),
          suffixIcon: suffixIcon,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.transparent,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 18,
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordStrengthIndicator(String password) {
    int strength = _calculatePasswordStrength(password);
    String strengthText = _getStrengthText(strength);
    Color strengthColor = _getStrengthColor(strength);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.getTextSecondaryColor(context).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: strength / 4,
                  child: Container(
                    decoration: BoxDecoration(
                      color: strengthColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              strengthText,
              style: TextStyle(
                color: strengthColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        if (password.isNotEmpty && strength < 3) ...[
          const SizedBox(height: 8),
          Text(
            _getPasswordHints(password),
            style: TextStyle(
              color: AppColors.getTextSecondaryColor(context),
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  int _calculatePasswordStrength(String password) {
    if (password.isEmpty) return 0;
    
    int strength = 0;
    
    // Length check
    if (password.length >= 8) strength++;
    
    // Contains lowercase
    if (password.contains(RegExp(r'[a-z]'))) strength++;
    
    // Contains uppercase
    if (password.contains(RegExp(r'[A-Z]'))) strength++;
    
    // Contains numbers
    if (password.contains(RegExp(r'[0-9]'))) strength++;
    
    // Contains special characters
    if (password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) strength++;
    
    return strength > 4 ? 4 : strength;
  }

  String _getStrengthText(int strength) {
    switch (strength) {
      case 0:
      case 1:
        return 'Weak';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      case 4:
        return 'Strong';
      default:
        return 'Weak';
    }
  }

  Color _getStrengthColor(int strength) {
    switch (strength) {
      case 0:
      case 1:
        return Colors.red;
      case 2:
        return Colors.orange;
      case 3:
        return Colors.blue;
      case 4:
        return Colors.green;
      default:
        return Colors.red;
    }
  }

  String _getPasswordHints(String password) {
    List<String> hints = [];
    
    if (password.length < 8) hints.add("At least 8 characters");
    if (!password.contains(RegExp(r'[a-z]'))) hints.add("lowercase letter");
    if (!password.contains(RegExp(r'[A-Z]'))) hints.add("uppercase letter");
    if (!password.contains(RegExp(r'[0-9]'))) hints.add("number");
    if (!password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) hints.add("special character");
    
    return "Add: ${hints.join(', ')}";
  }

  void _continue() async {
    if (!_validateInput()) return;

    setState(() => isLoading = true);

    try {
      // Update registration data with password
      final updatedData = widget.registrationData.copyWith(
        password: passwordController.text.trim(),
      );

      print("🔍 Password setup data: ${updatedData.toString()}");

      // Navigate to PIN setup
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => PINSetupScreen(
            registrationData: updatedData,
          ),
        ),
      );
    } catch (e) {
      _showErrorSnackBar("Error: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  bool _validateInput() {
    if (passwordController.text.isEmpty) {
      _showErrorSnackBar("Please enter a password");
      return false;
    }

    if (passwordController.text.length < 8) {
      _showErrorSnackBar("Password must be at least 8 characters");
      return false;
    }

    if (_calculatePasswordStrength(passwordController.text) < 2) {
      _showErrorSnackBar("Password is too weak. Please create a stronger password");
      return false;
    }

    if (passwordController.text != confirmPasswordController.text) {
      _showErrorSnackBar("Passwords don't match");
      return false;
    }

    return true;
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  void dispose() {
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }
}