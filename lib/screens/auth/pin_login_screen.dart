// import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
// import 'package:fyptest1/data/app_colors.dart';
// import 'package:fyptest1/screens/auth/login_screen.dart';
// import 'package:fyptest1/views/widget_tree.dart';
// import 'package:fyptest1/services/auth_service.dart';
// import 'package:fyptest1/services/secure_storage_service.dart';

// class PINLoginScreen extends StatefulWidget {
//   const PINLoginScreen({super.key});

//   @override
//   State<PINLoginScreen> createState() => _PINLoginScreenState();
// }

// class _PINLoginScreenState extends State<PINLoginScreen> {
//   String pin = "";
//   int failAttempts = 0;
//   bool isLoading = false;
//   UserSession? currentUser;

//   @override
//   void initState() {
//     super.initState();
//     _loadUserInfo();
//   }

//   Future<void> _loadUserInfo() async {
//     currentUser = await AuthService.getCurrentSession();
//     setState(() {});
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Container(
//         decoration: BoxDecoration(
//           gradient: AppColors.getBackgroundGradient(context),
//         ),
//         child: SafeArea(
//           child: Padding(
//             padding: const EdgeInsets.all(30),
//             child: Column(
//               children: [
//                 const SizedBox(height: 50),
                
//                 // User info section
//                 Column(
//                   children: [
//                     Stack(
//                       children: [
//                         CircleAvatar(
//                           radius: 50,
//                           backgroundColor: AppColors.primaryPink.withOpacity(0.1),
//                           child: Icon(
//                             Icons.person,
//                             size: 50,
//                             color: AppColors.primaryPink,
//                           ),
//                         ),
//                         if (currentUser != null)
//                           Positioned(
//                             bottom: 0,
//                             right: 0,
//                             child: Container(
//                               padding: EdgeInsets.all(4),
//                               decoration: BoxDecoration(
//                                 color: Colors.green,
//                                 shape: BoxShape.circle,
//                               ),
//                               child: Icon(
//                                 Icons.check,
//                                 color: Colors.white,
//                                 size: 16,
//                               ),
//                             ),
//                           ),
//                       ],
//                     ),
//                     const SizedBox(height: 20),
                    
//                     Text(
//                       currentUser != null 
//                           ? "Welcome back, ${currentUser!.username}!"
//                           : "Welcome Back!",
//                       style: TextStyle(
//                         fontSize: 24,
//                         fontWeight: FontWeight.bold,
//                         color: AppColors.getTextPrimaryColor(context),
//                       ),
//                       textAlign: TextAlign.center,
//                     ),
//                     const SizedBox(height: 8),
                    
//                     Text(
//                       "Enter your PIN to continue",
//                       style: TextStyle(
//                         fontSize: 16,
//                         color: AppColors.getTextSecondaryColor(context),
//                       ),
//                     ),
                    
//                     if (currentUser?.email != null)
//                       Padding(
//                         padding: const EdgeInsets.only(top: 8),
//                         child: Text(
//                           currentUser!.email,
//                           style: TextStyle(
//                             fontSize: 14,
//                             color: AppColors.getTextSecondaryColor(context).withOpacity(0.7),
//                           ),
//                         ),
//                       ),
//                   ],
//                 ),
                
//                 Expanded(
//                   child: Column(
//                     mainAxisAlignment: MainAxisAlignment.center,
//                     children: [
//                       // PIN dots display
//                       Row(
//                         mainAxisAlignment: MainAxisAlignment.center,
//                         children: List.generate(6, (index) {
//                           bool isFilled = index < pin.length;
                          
//                           return AnimatedContainer(
//                             duration: Duration(milliseconds: 200),
//                             margin: const EdgeInsets.symmetric(horizontal: 8),
//                             width: 16,
//                             height: 16,
//                             decoration: BoxDecoration(
//                               shape: BoxShape.circle,
//                               color: isFilled 
//                                   ? AppColors.primaryPink 
//                                   : AppColors.getTextSecondaryColor(context).withOpacity(0.3),
//                               border: Border.all(
//                                 color: isFilled 
//                                     ? AppColors.primaryPink 
//                                     : AppColors.getTextSecondaryColor(context).withOpacity(0.5),
//                                 width: 1,
//                               ),
//                             ),
//                           );
//                         }),
//                       ),
//                       const SizedBox(height: 20),
                      
//                       if (failAttempts > 0)
//                         Container(
//                           padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
//                           decoration: BoxDecoration(
//                             color: Colors.red.withOpacity(0.1),
//                             borderRadius: BorderRadius.circular(8),
//                             border: Border.all(color: Colors.red.withOpacity(0.3)),
//                           ),
//                           child: Text(
//                             "Wrong PIN. ${3 - failAttempts} attempts remaining",
//                             style: TextStyle(
//                               color: Colors.red,
//                               fontSize: 14,
//                               fontWeight: FontWeight.w500,
//                             ),
//                           ),
//                         ),
                      
//                       const SizedBox(height: 40),
                      
//                       // Number pad
//                       _buildNumberPad(),
                      
//                       const SizedBox(height: 30),
                      
//                       // Alternative actions
//                       Row(
//                         mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//                         children: [
//                           TextButton(
//                             onPressed: () {
//                               Navigator.pushReplacement(
//                                 context,
//                                 MaterialPageRoute(
//                                   builder: (context) => LoginScreen(),
//                                 ),
//                               );
//                             },
//                             child: Text(
//                               "Use Password",
//                               style: TextStyle(
//                                 color: AppColors.primaryPink,
//                                 fontWeight: FontWeight.w600,
//                               ),
//                             ),
//                           ),
//                           Container(
//                             width: 1,
//                             height: 20,
//                             color: AppColors.getTextSecondaryColor(context).withOpacity(0.3),
//                           ),
//                           TextButton(
//                             onPressed: _logout,
//                             child: Text(
//                               "Switch Account",
//                               style: TextStyle(
//                                 color: AppColors.getTextSecondaryColor(context),
//                                 fontWeight: FontWeight.w600,
//                               ),
//                             ),
//                           ),
//                         ],
//                       ),
//                     ],
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildNumberPad() {
//     return Column(
//       children: [
//         // Numbers 1-3
//         Row(
//           mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//           children: [1, 2, 3].map((number) => _buildNumberButton(number.toString())).toList(),
//         ),
//         const SizedBox(height: 20),
        
//         // Numbers 4-6
//         Row(
//           mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//           children: [4, 5, 6].map((number) => _buildNumberButton(number.toString())).toList(),
//         ),
//         const SizedBox(height: 20),
        
//         // Numbers 7-9
//         Row(
//           mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//           children: [7, 8, 9].map((number) => _buildNumberButton(number.toString())).toList(),
//         ),
//         const SizedBox(height: 20),
        
//         // 0 and delete
//         Row(
//           mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//           children: [
//             const SizedBox(width: 70), // Spacer
//             _buildNumberButton("0"),
//             _buildDeleteButton(),
//           ],
//         ),
//       ],
//     );
//   }

//   Widget _buildNumberButton(String number) {
//     return GestureDetector(
//       onTap: () => _onNumberPressed(number),
//       child: AnimatedContainer(
//         duration: Duration(milliseconds: 150),
//         width: 70,
//         height: 70,
//         decoration: BoxDecoration(
//           color: AppColors.getSurfaceColor(context),
//           shape: BoxShape.circle,
//           boxShadow: [
//             BoxShadow(
//               color: AppColors.getShadowColor(context),
//               blurRadius: 5,
//               offset: const Offset(0, 2),
//             ),
//           ],
//         ),
//         child: Center(
//           child: Text(
//             number,
//             style: TextStyle(
//               fontSize: 24,
//               fontWeight: FontWeight.bold,
//               color: AppColors.getTextPrimaryColor(context),
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildDeleteButton() {
//     return GestureDetector(
//       onTap: _onDeletePressed,
//       child: Container(
//         width: 70,
//         height: 70,
//         decoration: BoxDecoration(
//           color: AppColors.getSurfaceColor(context),
//           shape: BoxShape.circle,
//           boxShadow: [
//             BoxShadow(
//               color: AppColors.getShadowColor(context),
//               blurRadius: 5,
//               offset: const Offset(0, 2),
//             ),
//           ],
//         ),
//         child: Center(
//           child: Icon(
//             Icons.backspace_outlined,
//             size: 24,
//             color: AppColors.getTextPrimaryColor(context),
//           ),
//         ),
//       ),
//     );
//   }

//   void _onNumberPressed(String number) {
//     if (pin.length < 6 && !isLoading) {
//       setState(() {
//         pin += number;
//         if (pin.length == 6) {
//           _validatePIN();
//         }
//       });
//     }
//   }

//   void _onDeletePressed() {
//     if (pin.isNotEmpty && !isLoading) {
//       setState(() {
//         pin = pin.substring(0, pin.length - 1);
//       });
//     }
//   }

//   void _validatePIN() async {
//     setState(() => isLoading = true);

//     try {
//       await Future.delayed(const Duration(milliseconds: 500)); // Small delay for UX
      
//       bool isPINCorrect = await AuthService.verifyPIN(pin);
      
//       if (isPINCorrect) {
//         // PIN correct, navigate to main app
//         Navigator.pushAndRemoveUntil(
//           context,
//           MaterialPageRoute(
//             builder: (context) => const WidgetTree(),
//           ),
//           (route) => false,
//         );
//       } else {
//         // PIN incorrect
//         setState(() {
//           failAttempts++;
//           pin = "";
          
//           if (failAttempts >= 3) {
//             // 3 failed attempts, require password login
//             _showMaxAttemptsDialog();
//           }
//         });
        
//         // Vibrate on error (if available)
//         _showPinError();
//       }
//     } catch (e) {
//       _showError("PIN validation failed: $e");
//       setState(() {
//         pin = "";
//       });
//     } finally {
//       setState(() => isLoading = false);
//     }
//   }

//   void _showPinError() {
//     // Add a shake animation or visual feedback
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text("Incorrect PIN"),
//         backgroundColor: Colors.red,
//         duration: Duration(seconds: 2),
//       ),
//     );
//   }

//   void _showMaxAttemptsDialog() {
//     showDialog(
//       context: context,
//       barrierDismissible: false,
//       builder: (context) => AlertDialog(
//         title: Text("Too Many Attempts"),
//         content: Text("You've entered an incorrect PIN 3 times. Please use your password to login."),
//         actions: [
//           TextButton(
//             onPressed: () {
//               Navigator.of(context).pop();
//               Navigator.pushReplacement(
//                 context,
//                 MaterialPageRoute(
//                   builder: (context) => LoginScreen(),
//                 ),
//               );
//             },
//             child: Text("Use Password"),
//           ),
//         ],
//       ),
//     );
//   }

//   void _logout() async {
//     bool? confirmed = await showDialog<bool>(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: Text("Switch Account"),
//         content: Text("Are you sure you want to logout and switch to a different account?"),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.pop(context, false),
//             child: Text("Cancel"),
//           ),
//           TextButton(
//             onPressed: () => Navigator.pop(context, true),
//             child: Text(
//               "Logout",
//               style: TextStyle(color: Colors.red),
//             ),
//           ),
//         ],
//       ),
//     );

//     if (confirmed == true) {
//       await AuthService.logout();
//       Navigator.pushAndRemoveUntil(
//         context,
//         MaterialPageRoute(
//           builder: (context) => LoginScreen(),
//         ),
//         (route) => false,
//       );
//     }
//   }

//   void _showError(String message) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(message),
//         backgroundColor: Colors.red,
//       ),
//     );
//   }
// }