// import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
// import 'package:fyptest1/data/app_colors.dart';
// import 'package:fyptest1/screens/auth/pin_login_screen.dart';
// import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
// import 'package:fyptest1/services/auth_service.dart';

// class TwoFactorScreen extends StatefulWidget {
//   final String email;

//   const TwoFactorScreen({
//     super.key,
//     required this.email,
//   });

//   @override
//   State<TwoFactorScreen> createState() => _TwoFactorScreenState();
// }

// class _TwoFactorScreenState extends State<TwoFactorScreen> {
//   final List<TextEditingController> codeControllers = List.generate(6, (_) => TextEditingController());
//   final List<FocusNode> focusNodes = List.generate(6, (_) => FocusNode());
//   bool isLoading = false;
//   bool canResend = false;
//   int resendCountdown = 60;
  
//   @override
//   void initState() {
//     super.initState();
//     _startResendCountdown();
//     _sendInitial2FA();
//   }

//   Future<void> _sendInitial2FA() async {
//     await AuthService.send2FACode(widget.email);
//   }

//   void _startResendCountdown() {
//     Future.delayed(Duration(seconds: 1), () {
//       if (mounted && resendCountdown > 0) {
//         setState(() {
//           resendCountdown--;
//         });
//         _startResendCountdown();
//       } else if (mounted) {
//         setState(() {
//           canResend = true;
//         });
//       }
//     });
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         leading: IconButton(
//           onPressed: () => Navigator.pop(context),
//           icon: Icon(
//             CupertinoIcons.back_ios,
//             color: AppColors.getTextPrimaryColor(context),
//           ),
//         ),
//         title: Text(
//           "Verification",
//           style: TextStyle(
//             color: AppColors.getTextPrimaryColor(context),
//             fontWeight: FontWeight.bold,
//           ),
//         ),
//         centerTitle: true,
//       ),
//       body: Container(
//         decoration: BoxDecoration(
//           gradient: AppColors.getBackgroundGradient(context),
//         ),
//         child: SafeArea(
//           child: Padding(
//             padding: const EdgeInsets.all(30),
//             child: Column(
//               children: [
//                 Expanded(
//                   child: Column(
//                     mainAxisAlignment: MainAxisAlignment.center,
//                     children: [
//                       Container(
//                         padding: EdgeInsets.all(20),
//                         decoration: BoxDecoration(
//                           color: AppColors.primaryPink.withOpacity(0.1),
//                           shape: BoxShape.circle,
//                         ),
//                         child: Icon(
//                           Icons.security,
//                           size: 60,
//                           color: AppColors.primaryPink,
//                         ),
//                       ),
//                       const SizedBox(height: 30),
                      
//                       Text(
//                         "New Device Detected",
//                         style: TextStyle(
//                           fontSize: 24,
//                           fontWeight: FontWeight.bold,
//                           color: AppColors.getTextPrimaryColor(context),
//                         ),
//                         textAlign: TextAlign.center,
//                       ),
//                       const SizedBox(height: 15),
                      
//                       RichText(
//                         textAlign: TextAlign.center,
//                         text: TextSpan(
//                           style: TextStyle(
//                             fontSize: 16,
//                             color: AppColors.getTextSecondaryColor(context),
//                           ),
//                           children: [
//                             TextSpan(text: "We sent a 6-digit verification code to\n"),
//                             TextSpan(
//                               text: widget.email,
//                               style: TextStyle(
//                                 fontWeight: FontWeight.bold,
//                                 color: AppColors.primaryPink,
//                               ),
//                             ),
//                           ],
//                         ),
//                       ),
//                       const SizedBox(height: 40),
                      
//                       // 2FA code input
//                       Row(
//                         mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//                         children: List.generate(6, (index) {
//                           return Container(
//                             width: 45,
//                             height: 55,
//                             decoration: BoxDecoration(
//                               color: AppColors.getSurfaceColor(context),
//                               borderRadius: BorderRadius.circular(12),
//                               border: Border.all(
//                                 color: codeControllers[index].text.isNotEmpty
//                                     ? AppColors.primaryPink
//                                     : AppColors.getTextSecondaryColor(context).withOpacity(0.3),
//                                 width: 2,
//                               ),
//                               boxShadow: [
//                                 BoxShadow(
//                                   color: AppColors.getShadowColor(context),
//                                   blurRadius: 5,
//                                   offset: const Offset(0, 2),
//                                 ),
//                               ],
//                             ),
//                             child: TextFormField(
//                               controller: codeControllers[index],
//                               focusNode: focusNodes[index],
//                               keyboardType: TextInputType.number,
//                               textAlign: TextAlign.center,
//                               maxLength: 1,
//                               style: TextStyle(
//                                 fontSize: 20,
//                                 fontWeight: FontWeight.bold,
//                                 color: AppColors.getTextPrimaryColor(context),
//                               ),
//                               decoration: const InputDecoration(
//                                 counterText: "",
//                                 border: OutlineInputBorder(
//                                   borderSide: BorderSide.none,
//                                 ),
//                                 contentPadding: EdgeInsets.zero,
//                               ),
//                               onChanged: (value) {
//                                 setState(() {}); // Update border color
                                
//                                 if (value.isNotEmpty && index < 5) {
//                                   focusNodes[index + 1].requestFocus();
//                                 }
//                                 if (value.isEmpty && index > 0) {
//                                   focusNodes[index - 1].requestFocus();
//                                 }
                                
//                                 // Auto-verify when all fields are filled
//                                 if (index == 5 && value.isNotEmpty) {
//                                   _verify2FA();
//                                 }
//                               },
//                             ),
//                           );
//                         }),
//                       ),
//                       const SizedBox(height: 30),
                      
//                       // Resend code button
//                       TextButton(
//                         onPressed: canResend ? _resendCode : null,
//                         child: Text(
//                           canResend 
//                               ? "Didn't receive code? Resend"
//                               : "Resend code in ${resendCountdown}s",
//                           style: TextStyle(
//                             color: canResend 
//                                 ? AppColors.primaryPink 
//                                 : AppColors.getTextSecondaryColor(context),
//                             fontWeight: FontWeight.w600,
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
                
//                 // Verify button
//                 Container(
//                   width: double.infinity,
//                   height: 55,
//                   decoration: BoxDecoration(
//                     gradient: _isCodeComplete() 
//                         ? AppColors.primaryPinkGradient
//                         : LinearGradient(
//                             colors: [
//                               AppColors.getTextSecondaryColor(context).withOpacity(0.3),
//                               AppColors.getTextSecondaryColor(context).withOpacity(0.3),
//                             ],
//                           ),
//                     borderRadius: BorderRadius.circular(30),
//                     boxShadow: _isCodeComplete() ? [
//                       BoxShadow(
//                         color: AppColors.primaryPink.withOpacity(0.4),
//                         blurRadius: 15,
//                         offset: const Offset(0, 8),
//                       ),
//                     ] : [],
//                   ),
//                   child: Material(
//                     color: Colors.transparent,
//                     child: InkWell(
//                       borderRadius: BorderRadius.circular(30),
//                       onTap: (_isCodeComplete() && !isLoading) ? _verify2FA : null,
//                       child: Center(
//                         child: isLoading
//                             ? const CircularProgressIndicator(color: Colors.white)
//                             : Text(
//                                 "Verify Code",
//                                 style: TextStyle(
//                                   color: _isCodeComplete() 
//                                       ? Colors.white 
//                                       : AppColors.getTextSecondaryColor(context),
//                                   fontSize: 16,
//                                   fontWeight: FontWeight.bold,
//                                 ),
//                               ),
//                       ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   bool _isCodeComplete() {
//     return codeControllers.every((controller) => controller.text.isNotEmpty);
//   }

//   void _verify2FA() async {
//     if (!_isCodeComplete()) {
//       _showError("Please enter the complete verification code");
//       return;
//     }

//     String code = codeControllers.map((controller) => controller.text).join();
    
//     setState(() => isLoading = true);

//     try {
//       bool isValid = await AuthService.verify2FA(code);
      
//       if (isValid) {
//         _showSuccess("Verification successful!");
        
//         await Future.delayed(Duration(seconds: 1));
        
//         // Check if user has PIN setup
//         bool hasPIN = await AuthService.hasPINSetup();
        
//         if (hasPIN) {
//           Navigator.pushReplacement(
//             context,
//             MaterialPageRoute(
//               builder: (context) => PINLoginScreen(),
//             ),
//           );
//         } else {
//           Navigator.pushReplacement(
//             context,
//             MaterialPageRoute(
//               builder: (context) => PINSetupScreen(),
//             ),
//           );
//         }
//       } else {
//         _showError("Invalid verification code. Please try again.");
//         _clearCode();
//       }
//     } catch (e) {
//       _showError("Verification failed: $e");
//       _clearCode();
//     } finally {
//       setState(() => isLoading = false);
//     }
//   }

//   void _resendCode() async {
//     setState(() {
//       canResend = false;
//       resendCountdown = 60;
//     });
    
//     _startResendCountdown();
    
//     bool sent = await AuthService.send2FACode(widget.email);
//     if (sent) {
//       _showSuccess("Verification code has been resent");
//     } else {
//       _showError("Failed to resend code. Please try again.");
//     }
//   }

//   void _clearCode() {
//     for (var controller in codeControllers) {
//       controller.clear();
//     }
//     focusNodes[0].requestFocus();
//     setState(() {});
//   }

//   void _showError(String message) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(message),
//         backgroundColor: Colors.red,
//       ),
//     );
//   }

//   void _showSuccess(String message) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(message),
//         backgroundColor: Colors.green,
//       ),
//     );
//   }

//   @override
//   void dispose() {
//     for (var controller in codeControllers) {
//       controller.dispose();
//     }
//     for (var focusNode in focusNodes) {
//       focusNode.dispose();
//     }
//     super.dispose();
//   }
// }