import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:country_picker/country_picker.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/models/user_registration_data.dart';
import 'package:fyptest1/screens/auth/registration_complete_screen.dart';
import 'package:fyptest1/services/registration_service.dart'; 

class UserDetailsScreen extends StatefulWidget {
  final UserRegistrationData registrationData;

  const UserDetailsScreen({
    super.key,
    required this.registrationData,
  });

  @override
  State<UserDetailsScreen> createState() => _UserDetailsScreenState();
}

class _UserDetailsScreenState extends State<UserDetailsScreen> {
  final TextEditingController nameController = TextEditingController();
  DateTime? selectedDate;
  bool isLoading = false;
  
  Country selectedCountry = Country(
    phoneCode: "60",
    countryCode: "MY",
    e164Sc: 0,
    geographic: true,
    level: 1,
    name: "Malaysia",
    example: "Malaysia",
    displayName: "Malaysia",
    displayNameNoCountryCode: "MY",
    e164Key: "",
  );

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
        title: Text(
          "Personal Details",
          style: TextStyle(
            color: AppColors.getTextPrimaryColor(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 20),
                        
                        // Progress indicator
                        _buildProgressIndicator(),
                        const SizedBox(height: 30),
                        
                        Text(
                          "Tell us about yourself",
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppColors.getTextPrimaryColor(context),
                          ),
                        ),
                        const SizedBox(height: 10),
                        
                        Text(
                          "We need some basic information to complete your profile",
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.getTextSecondaryColor(context),
                          ),
                        ),
                        const SizedBox(height: 30),
                        
                        // Full Name field
                        _buildSectionTitle("Full Name"),
                        const SizedBox(height: 8),
                        _buildInputField(
                          controller: nameController,
                          hintText: "Enter your full name",
                          prefixIcon: Icons.person_outline,
                        ),
                        const SizedBox(height: 20),
                        
                        // Country field
                        _buildSectionTitle("Country"),
                        const SizedBox(height: 8),
                        _buildCountryField(),
                        const SizedBox(height: 20),
                        
                        // Phone Number field (read-only)
                        _buildSectionTitle("Phone Number"),
                        const SizedBox(height: 8),
                        _buildPhoneField(),
                        const SizedBox(height: 20),
                        
                        // Date of Birth field
                        _buildSectionTitle("Date of Birth"),
                        const SizedBox(height: 8),
                        _buildDateField(),
                      ],
                    ),
                  ),
                ),
                
                // Create Account button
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
                      onTap: isLoading ? null : _createAccount,
                      child: Center(
                        child: isLoading
                            ? const CircularProgressIndicator(color: Colors.white)
                            : const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CupertinoIcons.checkmark_circle_fill,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    "Create Account",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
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

  Widget _buildProgressIndicator() {
    double progress = widget.registrationData.progressPercentage / 100.0;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Almost done! ${widget.registrationData.progressPercentage}% complete",
          style: TextStyle(
            fontSize: 12,
            color: AppColors.getTextSecondaryColor(context),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: progress,
          backgroundColor: AppColors.getTextSecondaryColor(context).withOpacity(0.2),
          valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryPink),
          minHeight: 6,
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.getTextPrimaryColor(context),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool enabled = true,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: enabled 
            ? AppColors.getSurfaceColor(context)
            : AppColors.getSurfaceColor(context).withOpacity(0.5),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: AppColors.getShadowColor(context),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: enabled 
              ? AppColors.getTextPrimaryColor(context)
              : AppColors.getTextSecondaryColor(context),
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: AppColors.getTextSecondaryColor(context).withOpacity(0.7),
          ),
          prefixIcon: Container(
            padding: const EdgeInsets.all(15),
            child: Icon(
              prefixIcon,
              color: AppColors.primaryPink,
              size: 20,
            ),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.transparent,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildCountryField() {
    return GestureDetector(
      onTap: _showCountryPicker,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: AppColors.getShadowColor(context),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Row(
          children: [
            Icon(
              Icons.public,
              color: AppColors.primaryPink,
              size: 20,
            ),
            const SizedBox(width: 15),
            Text(
              "${selectedCountry.flagEmoji} ${selectedCountry.name}",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.getTextPrimaryColor(context),
              ),
            ),
            const Spacer(),
            Icon(
              Icons.arrow_drop_down,
              color: AppColors.getTextSecondaryColor(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneField() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(context).withOpacity(0.5),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: AppColors.getShadowColor(context),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Row(
        children: [
          Icon(
            Icons.phone_outlined,
            color: AppColors.primaryPink,
            size: 20,
          ),
          const SizedBox(width: 15),
          Text(
            widget.registrationData.displayPhoneNumber,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.getTextSecondaryColor(context),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              "Verified",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.green,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateField() {
    return GestureDetector(
      onTap: _selectDate,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: AppColors.getShadowColor(context),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today,
              color: AppColors.primaryPink,
              size: 20,
            ),
            const SizedBox(width: 15),
            Text(
              selectedDate != null
                  ? "${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}"
                  : "Select your date of birth",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: selectedDate != null
                    ? AppColors.getTextPrimaryColor(context)
                    : AppColors.getTextSecondaryColor(context).withOpacity(0.7),
              ),
            ),
            const Spacer(),
            Icon(
              Icons.arrow_drop_down,
              color: AppColors.getTextSecondaryColor(context),
            ),
          ],
        ),
      ),
    );
  }

  void _showCountryPicker() {
    showCountryPicker(
      context: context,
      countryListTheme: CountryListThemeData(
        backgroundColor: AppColors.getSurfaceColor(context),
        textStyle: TextStyle(color: AppColors.getTextPrimaryColor(context)),
        searchTextStyle: TextStyle(color: AppColors.getTextPrimaryColor(context)),
      ),
      onSelect: (country) {
        setState(() {
          selectedCountry = country;
        });
      },
    );
  }

  void _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now().subtract(const Duration(days: 6570)), // 18 years ago
      firstDate: DateTime(1900),
      lastDate: DateTime.now().subtract(const Duration(days: 4380)), // Must be at least 12 years old
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.primaryPink,
              onPrimary: Colors.white,
              surface: AppColors.getSurfaceColor(context),
              onSurface: AppColors.getTextPrimaryColor(context),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
      });
    }
  }

  void _createAccount() async {
    if (!_validateInput()) return;

    setState(() => isLoading = true);

    try {
      // Update registration data with user details
      final completeData = widget.registrationData.copyWith(
        username: nameController.text.trim(),
        country: selectedCountry.name,
        dateOfBirth: selectedDate,
      );

      print("🔍 Complete registration data: ${completeData.toString()}");

      // Check if all required fields are present
      if (!completeData.isComplete) {
        throw Exception("Registration data is incomplete");
      }

      // 使用 RegistrationService 来完成注册
      final result = await RegistrationService.completeRegistration(
        registrationData: completeData,
      );

      if (result.success && result.user != null) {
        print("✅ User created successfully: ${result.user!.email}");

        // Navigate to success screen with proper parameters
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => RegistrationCompleteScreen(
              userEmail: result.user!.email,  // 传递实际的邮箱
              userId: result.user!.id,        // 传递实际的用户ID
            ),
          ),
          (route) => false,
        );
      } else {
        throw Exception(result.message);
      }

    } catch (e) {
      print("❌ Registration failed: $e");
      _showErrorSnackBar("Registration failed: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  bool _validateInput() {
    if (nameController.text.trim().isEmpty) {
      _showErrorSnackBar("Please enter your full name");
      return false;
    }

    if (nameController.text.trim().length < 2) {
      _showErrorSnackBar("Name must be at least 2 characters");
      return false;
    }

    if (selectedDate == null) {
      _showErrorSnackBar("Please select your date of birth");
      return false;
    }

    // Check if user is at least 12 years old
    final age = DateTime.now().difference(selectedDate!).inDays / 365;
    if (age < 12) {
      _showErrorSnackBar("You must be at least 12 years old to register");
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
    nameController.dispose();
    super.dispose();
  }
}