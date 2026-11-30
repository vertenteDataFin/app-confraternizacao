import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/employee_validation_service.dart';
import '../../widgets/custom_text_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _authService = AuthService();
  final _employeeService = EmployeeValidationService();
  final _formKey = GlobalKey<FormState>();

  bool _isRegistering = false;
  bool _isLoading = false;
  bool _obscurePassword = true;

  // Controllers
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _registrationController = TextEditingController();
  
  String _selectedDepartment = AppConstants.departments.first;
  String _selectedRole = AppConstants.roleEmployee;
  Map<String, dynamic>? _validatedEmployee;
  List<Map<String, dynamic>> _nameSuggestions = [];
  bool _showNameSuggestions = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _registrationController.dispose();
    super.dispose();
  }

  void _selectEmployee(Map<String, dynamic> emp) {
    setState(() {
      _validatedEmployee = emp;
      _nameController.text = emp['name'] as String? ?? '';
      _registrationController.text = emp['registration'] as String? ?? '';
      final sector = emp['sector'] as String? ?? '';
      if (AppConstants.departments.contains(sector)) {
        _selectedDepartment = sector;
      }
      _nameSuggestions = [];
      _showNameSuggestions = false;
    });
  }

  Future<void> _checkRegistration(String val) async {
    final clean = val.trim();
    if (clean.isEmpty) {
      setState(() {
        _validatedEmployee = null;
        _nameSuggestions = [];
        _showNameSuggestions = false;
      });
      return;
    }

    final emp = await _employeeService.findByRegistration(clean);
    if (mounted) {
      if (emp != null) {
        _selectEmployee(emp);
      } else {
        setState(() {
          _validatedEmployee = null;
        });
      }
    }
  }

  Future<void> _onNameChanged(String val) async {
    final clean = val.trim();
    if (clean.length < 2) {
      setState(() {
        _nameSuggestions = [];
        _showNameSuggestions = false;
      });
      return;
    }

    final suggestions = await _employeeService.searchByNameSuggestions(clean);
    if (mounted) {
      setState(() {
        _nameSuggestions = suggestions;
        _showNameSuggestions = suggestions.isNotEmpty;
      });
    }

    // Se houver correspondência exata de nome
    final exact = await _employeeService.findByName(clean);
    if (exact != null && mounted) {
      _selectEmployee(exact);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      if (_isRegistering) {
        final isProvisional = _validatedEmployee == null;
        final isManager = _selectedRole == AppConstants.roleManager;

        await _authService.registerWithEmailAndPassword(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
          registration: _registrationController.text.trim(),
          department: _selectedDepartment,
          role: _selectedRole,
          isProvisional: isProvisional,
          provisionalReason: isProvisional ? 'Colaborador Novo / Não localizado na folha' : null,
        );

        if (mounted) {
          final String feedbackMsg;
          if (isManager) {
            feedbackMsg = 'Cadastro de Gestor realizado! Aguardando autorização do RH.';
          } else if (isProvisional) {
            feedbackMsg = 'Cadastro provisório realizado! O RH validará seu acesso.';
          } else {
            feedbackMsg = 'Conta criada com sucesso!';
          }

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(feedbackMsg),
              backgroundColor: (isManager || isProvisional) ? AppColors.pending : AppColors.approved,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else {
        await _authService.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      }
    } catch (e) {
      if (mounted) {
        String msg = 'Ocorreu um erro. Verifique seus dados.';
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('user-not-found') || errStr.contains('wrong-password') || errStr.contains('invalid-credential')) {
          msg = 'E-mail ou senha incorretos.';
        } else if (errStr.contains('email-already-in-use')) {
          msg = 'Este e-mail já está em uso por outra conta.';
        } else if (errStr.contains('weak-password')) {
          msg = 'A senha deve ter pelo menos 6 caracteres.';
        } else if (errStr.contains('network-request-failed')) {
          msg = 'Falha de conexão. Verifique sua internet.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.rejected),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Digite um e-mail válido no campo para recuperar a senha.'),
          backgroundColor: AppColors.pending,
        ),
      );
      return;
    }

    try {
      await _authService.sendPasswordResetEmail(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('E-mail de recuperação enviado com sucesso!'),
            backgroundColor: AppColors.approved,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar e-mail: $e'),
            backgroundColor: AppColors.rejected,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Icon & Header
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.18),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset(
                          'assets/icon/app_icon.png',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            color: AppColors.primaryContainer,
                            child: const Icon(
                              Icons.access_time_filled_rounded,
                              size: 48,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    AppConstants.appName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    AppConstants.appTagline,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Login / Register Selector Card
                  Card(
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Tab selector
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() => _isRegistering = false),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    decoration: BoxDecoration(
                                      color: !_isRegistering
                                          ? AppColors.primary
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Entrar',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: !_isRegistering
                                            ? Colors.white
                                            : AppColors.textSecondary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() => _isRegistering = true),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _isRegistering
                                          ? AppColors.primary
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Criar Conta',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _isRegistering
                                            ? Colors.white
                                            : AppColors.textSecondary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Additional Registration Fields
                          if (_isRegistering) ...[
                            // 1. Nome Completo (com busca inteligente)
                            CustomTextField(
                              controller: _nameController,
                              labelText: 'Nome Completo',
                              hintText: 'Digite seu nome para buscar...',
                              prefixIcon: Icons.person_outline_rounded,
                              onChanged: _onNameChanged,
                              validator: (v) =>
                                  v == null || v.trim().isEmpty ? 'Informe seu nome' : null,
                            ),

                            // Sugestões interativas de busca por nome
                            if (_showNameSuggestions && _nameSuggestions.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Container(
                                constraints: const BoxConstraints(maxHeight: 220),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.primaryLight),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ListView.separated(
                                  shrinkWrap: true,
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  itemCount: _nameSuggestions.length,
                                  separatorBuilder: (_, _) => const Divider(height: 1),
                                  itemBuilder: (context, index) {
                                    final emp = _nameSuggestions[index];
                                    return ListTile(
                                      dense: true,
                                      leading: CircleAvatar(
                                        radius: 16,
                                        backgroundColor: AppColors.primaryContainer,
                                        child: Text(
                                          (emp['name'] as String? ?? 'U')[0].toUpperCase(),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                      title: Text(
                                        emp['name'] as String? ?? '',
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                      ),
                                      subtitle: Text(
                                        'Matrícula: ${emp['registration']} • ${emp['cargo']} • ${emp['unit']}',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                      ),
                                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppColors.primary),
                                      onTap: () => _selectEmployee(emp),
                                    );
                                  },
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),

                            // 2. Matrícula / Registro
                            CustomTextField(
                              controller: _registrationController,
                              labelText: 'Matrícula / Registro (Folha)',
                              hintText: 'Digite sua matrícula (Ex: 917, 139, 870)',
                              prefixIcon: Icons.badge_outlined,
                              keyboardType: TextInputType.number,
                              onChanged: _checkRegistration,
                              validator: (v) =>
                                  v == null || v.trim().isEmpty ? 'Informe sua matrícula' : null,
                            ),

                            // Feedback de validação da folha
                            if (_validatedEmployee != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.approvedLight,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppColors.approved.withValues(alpha: 0.4)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.verified_rounded, size: 20, color: AppColors.approved),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '✓ ${_validatedEmployee!['name']}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.approved,
                                            ),
                                          ),
                                          Text(
                                            '${_validatedEmployee!['cargo']} • ${_validatedEmployee!['unit']}',
                                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ] else if (_registrationController.text.trim().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.pendingLight,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppColors.pending.withValues(alpha: 0.4)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.info_outline_rounded, size: 20, color: AppColors.pending),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Colaborador Novo / Fora da Folha',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.pending,
                                            ),
                                          ),
                                          Text(
                                            'Sua conta será criada como provisória e passará por validação do RH/Administração.',
                                            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),

                            // Setor Dropdown
                            const Text(
                              'Setor / Departamento',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedDepartment,
                              items: AppConstants.departments.map((dep) {
                                return DropdownMenuItem(
                                  value: dep,
                                  child: Text(dep, style: const TextStyle(fontSize: 14)),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedDepartment = val);
                              },
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.business_outlined, size: 20, color: AppColors.textSecondary),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Papel no Sistema
                            const Text(
                              'Tipo de Acesso',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(
                                  value: AppConstants.roleEmployee,
                                  label: Text('Colaborador', style: TextStyle(fontSize: 12)),
                                  icon: Icon(Icons.person, size: 16),
                                ),
                                ButtonSegment(
                                  value: AppConstants.roleManager,
                                  label: Text('Gestor', style: TextStyle(fontSize: 12)),
                                  icon: Icon(Icons.supervisor_account, size: 16),
                                ),
                              ],
                              selected: {_selectedRole},
                              onSelectionChanged: (set) {
                                setState(() => _selectedRole = set.first);
                              },
                            ),
                            if (_selectedRole == AppConstants.roleManager) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.pendingLight,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.pending.withValues(alpha: 0.3)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.info_outline, size: 16, color: AppColors.pending),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'O acesso como Gestor requer autorização e validação prévia do Administrador / RH.',
                                        style: TextStyle(fontSize: 11, color: AppColors.pending, fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                          ],

                          // Email
                          CustomTextField(
                            controller: _emailController,
                            labelText: 'E-mail',
                            hintText: 'seu.email@empresa.com',
                            prefixIcon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Informe o e-mail';
                              if (!v.contains('@') || !v.contains('.')) return 'E-mail inválido';
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),

                          // Password
                          CustomTextField(
                            controller: _passwordController,
                            labelText: 'Senha',
                            hintText: '••••••••',
                            prefixIcon: Icons.lock_outline_rounded,
                            obscureText: _obscurePassword,
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: AppColors.textSecondary,
                                size: 20,
                              ),
                              onPressed: () =>
                                  setState(() => _obscurePassword = !_obscurePassword),
                            ),
                            validator: (v) {
                              if (v == null || v.isEmpty) return 'Informe a senha';
                              if (v.length < 6) return 'Mínimo de 6 caracteres';
                              return null;
                            },
                          ),

                          if (!_isRegistering) ...[
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _forgotPassword,
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: const Text(
                                  'Esqueceu a senha?',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),

                          // Submit Button
                          ElevatedButton(
                            onPressed: _isLoading ? null : _submit,
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    _isRegistering ? 'Cadastrar e Acessar' : 'Entrar no Sistema',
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
      ),
    );
  }
}
