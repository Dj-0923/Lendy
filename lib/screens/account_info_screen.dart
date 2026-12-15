// lib/screens/account_info_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import '../utils/college_programs.dart';
import '../utils/responsive_layout.dart';
import '../utils/year_level.dart';
import '../widgets/simple_header.dart';
import '../widgets/plain_text_field.dart';
import '../widgets/plain_dropdown_field.dart';
import '../widgets/primary_button.dart';
import '../widgets/app_notice.dart';

class AccountInfoScreen extends StatefulWidget {
  const AccountInfoScreen({super.key});

  @override
  State<AccountInfoScreen> createState() => _AccountInfoScreenState();
}

class _AccountInfoScreenState extends State<AccountInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstNameController;
  late final TextEditingController _middleNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _emailController;
  bool _isLoading = false;

  String? _selectedGender;
  CollegeProgram? _selectedCollege;
  FacultyCollege? _selectedFacultyCollege;
  String? _selectedYearLevel;
  String? _selectedBlock;

  /// The only two choices offered. Kept as a fixed list so the field can never
  /// hold anything else — a dropdown, not a text box, so nothing can be typed.
  static const List<String> _genders = ['Male', 'Female'];
  static const List<String> _yearLevels = yearLevelOptions;
  static const List<String> _blocks = [
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
    '11',
  ];
  static const double _collegeMenuMaxHeight =
      PlainDropdownField.menuRowHeight * 5;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    _firstNameController = TextEditingController(text: user?.firstName ?? '');
    _middleNameController = TextEditingController(text: user?.middleName ?? '');
    _lastNameController = TextEditingController(text: user?.lastName ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    if (user?.role == UserRole.faculty) {
      _selectedFacultyCollege = facultyCollegeFor(user?.college);
    } else {
      _selectedCollege = collegeProgramFor(user?.college);
    }
    _selectedYearLevel = yearLevelToDigit(user?.yearLevel);
    final savedBlock = user?.block;
    _selectedBlock = _blocks.contains(savedBlock) ? savedBlock : null;
    // Only keep a stored gender that is still one of the two choices — the
    // dropdown asserts if it is handed a value that is not in its item list.
    final savedGender = user?.gender;
    _selectedGender = _genders.contains(savedGender) ? savedGender : null;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _middleNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  String? _required(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) return '$fieldName is required';
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) return 'Email is required';
    final emailRegex = RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$');
    if (!emailRegex.hasMatch(value.trim())) return 'Enter a valid email';
    return null;
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final isFaculty =
        context.read<AuthProvider>().currentUser?.role == UserRole.faculty;
    final error = await context.read<AuthProvider>().updateProfile(
      firstName: _firstNameController.text,
      middleName: _middleNameController.text,
      lastName: _lastNameController.text,
      email: _emailController.text,
      gender: _selectedGender,
      college: isFaculty
          ? _selectedFacultyCollege?.short
          : _selectedCollege?.short,
      yearLevel: yearLevelToLabel(_selectedYearLevel),
      block: _selectedBlock,
    );
    setState(() => _isLoading = false);

    if (!mounted) return;

    if (error != null) {
      AppNotice.show(context, error, type: AppNoticeType.error);
      return;
    }

    AppNotice.show(
      context,
      'Account information updated.',
      type: AppNoticeType.success,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isFaculty =
        context.watch<AuthProvider>().currentUser?.role == UserRole.faculty;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const SimpleHeader(title: 'Account Info', compact: true),
          Expanded(
            child: ResponsiveContent(
              maxWidth: 620,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PlainTextField(
                        label: 'First name',
                        hint: 'e.g. Juan',
                        controller: _firstNameController,
                        validator: (v) => _required(v, 'First name'),
                      ),
                      const SizedBox(height: 16),
                      PlainTextField(
                        label: 'Middle name (optional)',
                        hint: 'e.g. Santos',
                        controller: _middleNameController,
                      ),
                      const SizedBox(height: 16),
                      PlainTextField(
                        label: 'Last name',
                        hint: 'e.g. Dela Cruz',
                        controller: _lastNameController,
                        validator: (v) => _required(v, 'Last name'),
                      ),
                      const SizedBox(height: 16),
                      PlainDropdownField<String>(
                        label: 'Gender',
                        hint: 'Select gender',
                        value: _selectedGender,
                        options: _genders,
                        labelOf: (g) => g,
                        onChanged: (value) =>
                            setState(() => _selectedGender = value),
                        validator: (value) =>
                            value == null ? 'Gender is required' : null,
                      ),
                      const SizedBox(height: 16),
                      PlainTextField(
                        label: 'Email Address',
                        hint: 'e.g. dhie@gmail.com',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        validator: _validateEmail,
                      ),
                      const SizedBox(height: 16),
                      if (isFaculty)
                        PlainDropdownField<FacultyCollege>(
                          label: 'College',
                          hint: 'Select college',
                          value: _selectedFacultyCollege,
                          options: facultyCollegeOptions,
                          menuMaxHeight: _collegeMenuMaxHeight,
                          labelOf: (college) => college.menuLabel,
                          onChanged: (college) =>
                              setState(() => _selectedFacultyCollege = college),
                        )
                      else
                        PlainDropdownField<CollegeProgram>(
                          label: 'Course',
                          hint: 'Select course',
                          value: _selectedCollege,
                          options: collegeProgramOptions,
                          menuMaxHeight: _collegeMenuMaxHeight,
                          labelOf: (program) => program.menuLabel,
                          onChanged: (program) =>
                              setState(() => _selectedCollege = program),
                        ),
                      if (!isFaculty) ...[
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: PlainDropdownField<String>(
                                label: 'Year level',
                                hint: 'Select year',
                                value: _selectedYearLevel,
                                options: _yearLevels,
                                labelOf: (yearLevel) => yearLevel,
                                onChanged: (yearLevel) => setState(
                                  () => _selectedYearLevel = yearLevel,
                                ),
                                validator: (yearLevel) =>
                                    validateYearLevel(yearLevel),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: PlainDropdownField<String>(
                                label: 'Block',
                                hint: 'Select block',
                                value: _selectedBlock,
                                options: _blocks,
                                menuMaxHeight:
                                    PlainDropdownField.menuRowHeight * 5,
                                labelOf: (block) => block,
                                onChanged: (block) =>
                                    setState(() => _selectedBlock = block),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 28),
                      PrimaryButton(
                        label: 'Save Changes',
                        isLoading: _isLoading,
                        onPressed: _handleSave,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
