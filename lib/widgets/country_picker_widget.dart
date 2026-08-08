import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:country_picker/country_picker.dart';
import 'package:fyptest1/data/app_colors.dart';

class CountrySelectorWidget extends StatelessWidget {
  final Country? selectedCountry;
  final Function(Country) onCountrySelected;
  final String? hint;
  final bool isRequired;

  const CountrySelectorWidget({
    super.key,
    this.selectedCountry,
    required this.onCountrySelected,
    this.hint,
    this.isRequired = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Text(
              hint!,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.getTextPrimaryColor(context),
              ),
            ),
          ),
        
        Container(
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selectedCountry != null 
                  ? AppColors.primaryPink.withOpacity(0.5)
                  : AppColors.getTextSecondaryColor(context).withOpacity(0.3),
              width: selectedCountry != null ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.getShadowColor(context),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ListTile(
            onTap: () => _showCountryPicker(context),
            leading: Container(
              width: 40,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: AppColors.getTextSecondaryColor(context).withOpacity(0.1),
              ),
              child: Center(
                child: selectedCountry != null
                    ? Text(
                        selectedCountry!.flagEmoji,
                        style: const TextStyle(fontSize: 20),
                      )
                    : Icon(
                        Icons.flag_outlined,
                        color: AppColors.getTextSecondaryColor(context),
                        size: 20,
                      ),
              ),
            ),
            title: Text(
              selectedCountry?.name ?? "Select your country",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: selectedCountry != null 
                    ? AppColors.getTextPrimaryColor(context)
                    : AppColors.getTextSecondaryColor(context),
              ),
            ),
            trailing: Icon(
              Icons.keyboard_arrow_down,
              color: AppColors.getTextSecondaryColor(context),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
          ),
        ),
        
        // Validation error display
        if (isRequired && selectedCountry == null)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              "Please select a country",
              style: TextStyle(
                color: Colors.red,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }

  void _showCountryPicker(BuildContext context) {
    showCountryPicker(
      context: context,
      showPhoneCode: true, // 显示电话代码
      onSelect: (Country country) {
        onCountrySelected(country);
      },
      // 自定义样式
      countryListTheme: CountryListThemeData(
        flagSize: 25,
        backgroundColor: AppColors.getBackgroundColor(context),
        textStyle: TextStyle(
          fontSize: 16,
          color: AppColors.getTextPrimaryColor(context),
        ),
        bottomSheetHeight: MediaQuery.of(context).size.height * 0.8,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20.0),
          topRight: Radius.circular(20.0),
        ),
        inputDecoration: InputDecoration(
          labelText: 'Search',
          hintText: 'Start typing to search',
          prefixIcon: const Icon(CupertinoIcons.search),
          border: OutlineInputBorder(
            borderSide: BorderSide(
              color: AppColors.getTextSecondaryColor(context).withOpacity(0.3),
            ),
          ),
        ),
      ),
      // Updated favorite countries - removed Malaysia priority, more diverse list
      favorite: <String>['US', 'GB', 'SG', 'AU', 'CA', 'DE', 'FR', 'JP', 'CN', 'MY'],
    );
  }
}

// Alternative: Simple tap version (No default country)
class CountryTapSelector extends StatelessWidget {
  final Country? selectedCountry;
  final Function(Country) onCountrySelected;
  final VoidCallback? onTap;
  final String? placeholder;

  const CountryTapSelector({
    super.key,
    this.selectedCountry,
    required this.onCountrySelected,
    this.onTap,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selectedCountry != null 
              ? AppColors.primaryPink.withOpacity(0.5)
              : AppColors.getTextSecondaryColor(context).withOpacity(0.3),
          width: selectedCountry != null ? 2 : 1,
        ),
      ),
      child: ListTile(
        onTap: onTap ?? () => _showCountryPicker(context),
        leading: Container(
          width: 32,
          height: 24,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: AppColors.getTextSecondaryColor(context).withOpacity(0.3),
            ),
          ),
          child: Center(
            child: selectedCountry != null
                ? Text(
                    selectedCountry!.flagEmoji,
                    style: const TextStyle(fontSize: 18),
                  )
                : Icon(
                    Icons.flag_outlined,
                    color: AppColors.getTextSecondaryColor(context),
                    size: 16,
                  ),
          ),
        ),
        title: Text(
          selectedCountry?.name ?? placeholder ?? "Select country", // No default country
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: selectedCountry != null 
                ? AppColors.getTextPrimaryColor(context)
                : AppColors.getTextSecondaryColor(context),
          ),
        ),
        trailing: Icon(
          Icons.keyboard_arrow_down,
          color: AppColors.getTextSecondaryColor(context),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
    );
  }

  void _showCountryPicker(BuildContext context) {
    showCountryPicker(
      context: context,
      showPhoneCode: true,
      onSelect: (Country country) {
        onCountrySelected(country);
      },
      countryListTheme: CountryListThemeData(
        flagSize: 25,
        backgroundColor: AppColors.getBackgroundColor(context),
        textStyle: TextStyle(
          fontSize: 16,
          color: AppColors.getTextPrimaryColor(context),
        ),
        bottomSheetHeight: MediaQuery.of(context).size.height * 0.8,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20.0),
          topRight: Radius.circular(20.0),
        ),
        inputDecoration: InputDecoration(
          labelText: 'Search',
          hintText: 'Start typing to search',
          prefixIcon: const Icon(CupertinoIcons.search),
          border: OutlineInputBorder(
            borderSide: BorderSide(
              color: AppColors.getTextSecondaryColor(context).withOpacity(0.3),
            ),
          ),
        ),
      ),
      // More diverse favorite countries list
      favorite: <String>['US', 'GB', 'SG', 'AU', 'CA', 'DE', 'FR', 'JP', 'CN', 'MY'],
    );
  }
}

// NEW: Enhanced version with better user experience
class SmartCountrySelector extends StatelessWidget {
  final Country? selectedCountry;
  final Function(Country) onCountrySelected;
  final String? hint;
  final String? placeholder;
  final bool isRequired;
  final bool showValidationError;

  const SmartCountrySelector({
    super.key,
    this.selectedCountry,
    required this.onCountrySelected,
    this.hint,
    this.placeholder,
    this.isRequired = true,
    this.showValidationError = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Text(
              hint!,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.getTextPrimaryColor(context),
              ),
            ),
          ),
        
        Container(
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: showValidationError && selectedCountry == null
                  ? Colors.red.withOpacity(0.5)
                  : selectedCountry != null 
                      ? AppColors.primaryPink.withOpacity(0.5)
                      : AppColors.getTextSecondaryColor(context).withOpacity(0.3),
              width: selectedCountry != null || showValidationError ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.getShadowColor(context),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ListTile(
            onTap: () => _showCountryPicker(context),
            leading: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 40,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: selectedCountry != null 
                    ? AppColors.primaryPink.withOpacity(0.1)
                    : AppColors.getTextSecondaryColor(context).withOpacity(0.1),
              ),
              child: Center(
                child: selectedCountry != null
                    ? Text(
                        selectedCountry!.flagEmoji,
                        style: const TextStyle(fontSize: 20),
                      )
                    : Icon(
                        Icons.public,
                        color: AppColors.getTextSecondaryColor(context),
                        size: 20,
                      ),
              ),
            ),
            title: Text(
              selectedCountry?.name ?? placeholder ?? "Choose your country",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: selectedCountry != null 
                    ? AppColors.getTextPrimaryColor(context)
                    : AppColors.getTextSecondaryColor(context),
              ),
            ),
            subtitle: selectedCountry != null 
                ? Text(
                    selectedCountry!.phoneCode,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.getTextSecondaryColor(context),
                    ),
                  )
                : null,
            trailing: AnimatedRotation(
              turns: 0,
              duration: const Duration(milliseconds: 200),
              child: Icon(
                Icons.keyboard_arrow_down,
                color: AppColors.getTextSecondaryColor(context),
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
          ),
        ),
        
        // Enhanced validation error display
        if (isRequired && showValidationError && selectedCountry == null)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline,
                  size: 16,
                  color: Colors.red,
                ),
                const SizedBox(width: 4),
                Text(
                  "Please select your country",
                  style: TextStyle(
                    color: Colors.red,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _showCountryPicker(BuildContext context) {
    showCountryPicker(
      context: context,
      showPhoneCode: true,
      onSelect: (Country country) {
        onCountrySelected(country);
      },
      countryListTheme: CountryListThemeData(
        flagSize: 25,
        backgroundColor: AppColors.getBackgroundColor(context),
        textStyle: TextStyle(
          fontSize: 16,
          color: AppColors.getTextPrimaryColor(context),
        ),
        bottomSheetHeight: MediaQuery.of(context).size.height * 0.8,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20.0),
          topRight: Radius.circular(20.0),
        ),
        inputDecoration: InputDecoration(
          labelText: 'Search countries',
          hintText: 'Type country name...',
          prefixIcon: Icon(
            CupertinoIcons.search,
            color: AppColors.primaryPink,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: AppColors.getTextSecondaryColor(context).withOpacity(0.3),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: AppColors.primaryPink,
              width: 2,
            ),
          ),
        ),
      ),
      // Global diverse favorite list - no specific country priority
      favorite: <String>['US', 'GB', 'DE', 'FR', 'CA', 'AU', 'SG', 'JP', 'CN', 'IN', 'BR', 'MY'],
    );
  }
}