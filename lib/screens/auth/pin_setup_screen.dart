import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/models/user_registration_data.dart';
import 'package:fyptest1/screens/user_detail_screen.dart';
import 'package:fyptest1/services/auth_service.dart';

class PINSetupScreen extends StatefulWidget {
  final UserRegistrationData? registrationData;

  const PINSetupScreen({
    super.key,
    this.registrationData,
  });

  @override
  State<PINSetupScreen> createState() => _PINSetupScreenState();
}

class _PINSetupScreenState extends State<PINSetupScreen> {
  String firstPin = "";
  String confirmPin = "";
  bool isConfirmingPin = false;
  bool isLoading = false;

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
          isConfirmingPin ? "Confirm PIN" : "Set up PIN",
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
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                children: [
                  
                  Icon(
                    CupertinoIcons.shield_fill,
                    size: 80,
                    color: AppColors.primaryPink,
                  ),
                  const SizedBox(height: 10),
                  
                  Text(
                    isConfirmingPin ? "Confirm Your PIN" : "Create a PIN",
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.getTextPrimaryColor(context),
                    ),
                  ),
                  const SizedBox(height: 15),
                  
                  Text(
                    isConfirmingPin 
                        ? "Please re-enter your PIN to confirm"
                        : "Set up a 6-digit PIN for secure transactions and quick access",
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.getTextSecondaryColor(context),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  
                  const SizedBox(height: 50),

                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(6, (index) {
                          String currentPin = isConfirmingPin ? confirmPin : firstPin;
                          bool isFilled = index < currentPin.length;
                          
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isFilled 
                                  ? AppColors.primaryPink 
                                  : AppColors.getTextSecondaryColor(context).withOpacity(0.3),
                              border: Border.all(
                                color: isFilled 
                                    ? AppColors.primaryPink 
                                    : AppColors.getTextSecondaryColor(context).withOpacity(0.5),
                                width: 1,
                              ),
                            ),
                          );
                        }),
                      ),
                      
                      const SizedBox(height: 40),
                      
                      _buildNumberPad(),
                    ],
                  ),
                  
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNumberPad() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [1, 2, 3].map((number) => _buildNumberButton(number.toString())).toList(),
        ),
        const SizedBox(height: 20),
        
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [4, 5, 6].map((number) => _buildNumberButton(number.toString())).toList(),
        ),
        const SizedBox(height: 20),
        
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [7, 8, 9].map((number) => _buildNumberButton(number.toString())).toList(),
        ),
        const SizedBox(height: 20),
        
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const SizedBox(width: 70),
            _buildNumberButton("0"),
            _buildDeleteButton(),
          ],
        ),
      ],
    );
  }

  Widget _buildNumberButton(String number) {
    return GestureDetector(
      onTap: () => _onNumberPressed(number),
      child: Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.getShadowColor(context),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            number,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.getTextPrimaryColor(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeleteButton() {
    return GestureDetector(
      onTap: _onDeletePressed,
      child: Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.getShadowColor(context),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            CupertinoIcons.delete_left,
            size: 24,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
      ),
    );
  }

  void _onNumberPressed(String number) {
    if (isLoading) return;
    
    if (isConfirmingPin) {
      if (confirmPin.length < 6) {
        setState(() {
          confirmPin += number;
          if (confirmPin.length == 6) {
            _validateAndSetupPin();
          }
        });
      }
    } else {
      if (firstPin.length < 6) {
        setState(() {
          firstPin += number;
          if (firstPin.length == 6) {
            _proceedToConfirmation();
          }
        });
      }
    }
  }

  void _onDeletePressed() {
    if (isLoading) return;
    
    if (isConfirmingPin) {
      if (confirmPin.isNotEmpty) {
        setState(() {
          confirmPin = confirmPin.substring(0, confirmPin.length - 1);
        });
      }
    } else {
      if (firstPin.isNotEmpty) {
        setState(() {
          firstPin = firstPin.substring(0, firstPin.length - 1);
        });
      }
    }
  }

  void _proceedToConfirmation() {
    setState(() {
      isConfirmingPin = true;
    });
  }

  void _validateAndSetupPin() async {
    if (firstPin != confirmPin) {
      _showError("PINs don't match. Please try again.");
      setState(() {
        firstPin = "";
        confirmPin = "";
        isConfirmingPin = false;
      });
      return;
    }

    setState(() => isLoading = true);

    try {
      await AuthService.setupPIN(firstPin);
      _showSuccess("PIN setup successful!");
      
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (widget.registrationData != null) {
        final updatedData = widget.registrationData!.copyWith(pin: firstPin);
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => UserDetailsScreen(
                registrationData: updatedData,
              ),
            ),
          );
        }
      } else {
        if (mounted) {
          Navigator.pop(context, true);
        }
      }
      
    } catch (e) {
      _showError("Failed to setup PIN: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showSuccess(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
        ),
      );
    }
  }
}