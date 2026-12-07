import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../data/models/event_rsvp_model.dart';
import '../../../data/services/employee_validation_service.dart';
import '../../../data/services/event_rsvp_service.dart';

String _normalizeText(String text) {
  var str = text.toLowerCase().trim();
  const withDia = 'ÀÁÂÃÄÅàáâãäåÒÓÔÕÕÖØòóôõöøÈÉÊËèéêëðÇçÐÌÍÎÏìíîïÙÚÛÜùúûüÑñŠšŸÿýŽž';
  const withoutDia = 'AAAAAAaaaaaaOOOOOOOooooooEEEEeeeeoCcDIIIIiiiiUUUUuuuuNnSsYyyZz';
  for (int i = 0; i < withDia.length; i++) {
    str = str.replaceAll(withDia[i], withoutDia[i]);
  }
  return str;
}

class _EmployeeRsvpEntry {
  final String registration;
  final String name;
  final String normalizedName;
  final String searchIndex;
  final String cargo;
  final String sector;
  final String unit;
  final String regional;
  final String unitGroup; // 'Pedra' ou 'Vertente'
  final bool isManual; // fora da folha: incluído pelo RH ou pela própria pessoa
  final bool isSelfRegistered; // a própria pessoa se incluiu ("sem cadastro")
  final bool isOrphan; // só existe a resposta; o nome não está em nenhuma lista
  final EventRsvpModel? rsvp;

  _EmployeeRsvpEntry({
    required this.registration,
    required this.name,
    required this.cargo,
    required this.sector,
    required this.unit,
    required this.regional,
    this.isManual = false,
    this.isSelfRegistered = false,
    this.isOrphan = false,
    this.rsvp,
  })  : normalizedName = _normalizeText(name),
        unitGroup = (regional.toLowerCase().contains('pedra') || unit.toLowerCase().contains('pedra'))
            ? 'Pedra'
            : 'Vertente',
        searchIndex = _normalizeText('$name $registration $cargo $sector $unit $regional');

  bool get hasResponded => rsvp != null;
  bool get isAttending => rsvp != null && rsvp!.isAttending;
  bool get isDeclined => rsvp != null && !rsvp!.isAttending;
  bool get isPending => rsvp == null;
}

class RsvpAdminDashboardScreen extends StatefulWidget {
  const RsvpAdminDashboardScreen({super.key});

  @override
  State<RsvpAdminDashboardScreen> createState() => _RsvpAdminDashboardScreenState();
}

class _RsvpAdminDashboardScreenState extends State<RsvpAdminDashboardScreen> {
  final _rsvpService = EventRsvpService();
  final _employeeService = EmployeeValidationService();
  final _searchController = TextEditingController();

  StreamSubscription<List<EventRsvpModel>>? _rsvpSubscription;

  List<Map<String, dynamic>> _allEmployees = [];
  Map<String, String> _hiddenEmployees = {}; // excluídos pelo RH (matrícula -> nome)
  List<EventRsvpModel> _allRsvps = [];
  List<_EmployeeRsvpEntry> _allEntries = [];

  bool _isLoadingEmployees = true;
  bool _isLoadingRsvps = true;

  String _searchQuery = '';
  String _selectedStatusFilter = 'Todos';
  String _selectedUnitFilter = 'Todas'; // Todas, Pedra, Vertente

  bool _isPedraExpanded = true;
  bool _isVertenteExpanded = true;

  @override
  void initState() {
    super.initState();
    _loadEmployees();
    // Mantém uma única assinatura contínua no Firestore (sem recriar a cada setState)
    _rsvpSubscription = _rsvpService.getAllRsvpsStream().listen((rsvps) {
      if (!mounted) return;
      _allRsvps = rsvps;
      _isLoadingRsvps = false;
      _rebuildMergedEntries();
      // Uma resposta nova pode ser de alguém que acabou de entrar sem cadastro
      _loadEmployees();
    });
  }

  Future<void> _loadEmployees() async {
    final employees = await _employeeService.getAllActiveEmployees();
    final hidden = await _employeeService.getHiddenEmployees();
    if (!mounted) return;
    _allEmployees = employees;
    _hiddenEmployees = hidden;
    _isLoadingEmployees = false;
    _rebuildMergedEntries();
  }

  @override
  void dispose() {
    _rsvpSubscription?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  String _normalizeReg(String reg) {
    final clean = reg.trim();
    final intVal = int.tryParse(clean);
    return intVal != null ? intVal.toString() : clean;
  }

  void _rebuildMergedEntries() {
    final Map<String, EventRsvpModel> rsvpByReg = {};
    for (final rsvp in _allRsvps) {
      rsvpByReg[_normalizeReg(rsvp.registration)] = rsvp;
    }

    final Set<String> matchedRegs = {};
    final List<_EmployeeRsvpEntry> entries = [];

    for (final emp in _allEmployees) {
      final reg = emp['registration']?.toString() ?? '';
      final normReg = _normalizeReg(reg);
      final rsvp = rsvpByReg[normReg];
      if (rsvp != null) {
        matchedRegs.add(normReg);
      }

      entries.add(
        _EmployeeRsvpEntry(
          registration: reg,
          name: emp['name']?.toString() ?? '',
          cargo: emp['cargo']?.toString() ?? '',
          sector: emp['sector']?.toString() ?? '',
          unit: emp['unit']?.toString() ?? '',
          regional: emp['regional']?.toString() ?? '',
          isManual: emp['manual'] == true,
          isSelfRegistered: emp['selfRegistered'] == true,
          rsvp: rsvp,
        ),
      );
    }

    // Inclui eventuais respostas no Firestore cuja matrícula não conste no JSON
    for (final rsvp in _allRsvps) {
      final normReg = _normalizeReg(rsvp.registration);
      if (!matchedRegs.contains(normReg)) {
        entries.add(
          _EmployeeRsvpEntry(
            registration: rsvp.registration,
            name: rsvp.name,
            cargo: rsvp.cargo,
            sector: rsvp.sector,
            unit: rsvp.unit,
            regional: rsvp.unit,
            isOrphan: true,
            rsvp: rsvp,
          ),
        );
      }
    }

    // Ordena em ordem alfabética (A-Z) uma única vez ao receber dados
    entries.sort((a, b) => a.normalizedName.compareTo(b.normalizedName));

    setState(() {
      _allEntries = entries;
    });
  }

  Future<void> _showAddEmployeeDialog() async {
    final nameController = TextEditingController();
    final regController = TextEditingController();
    final cargoController = TextEditingController();
    String? unitGroup;
    String? errorText;
    bool saving = false;

    final added = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> save() async {
            final name = nameController.text.trim();
            if (name.length < 3 || unitGroup == null) {
              setDialogState(() => errorText = 'Informe o nome completo e a festa (Pedra ou Vertente).');
              return;
            }
            setDialogState(() {
              saving = true;
              errorText = null;
            });
            try {
              final emp = await _employeeService.addExtraEmployee(
                name: name,
                unitGroup: unitGroup!,
                registration: regController.text,
                cargo: cargoController.text,
              );
              if (dialogContext.mounted) Navigator.of(dialogContext).pop(emp);
            } catch (e) {
              setDialogState(() {
                saving = false;
                errorText = e is StateError
                    ? e.message
                    : (e is TimeoutException
                        ? 'Não foi possível salvar agora. Verifique a internet e tente de novo.'
                        : 'Erro ao salvar: $e');
              });
            }
          }

          return AlertDialog(
            title: const Text('Adicionar funcionário'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Para quem ainda não está na folha. O nome passa a aparecer na busca da tela de confirmação.',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Nome completo *'),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Festa *',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: ['Pedra', 'Vertente'].map((u) {
                        final isSel = unitGroup == u;
                        return ChoiceChip(
                          label: Text('Fazenda $u'),
                          selected: isSel,
                          onSelected: (_) => setDialogState(() => unitGroup = u),
                          selectedColor: AppColors.primary,
                          backgroundColor: AppColors.surfaceVariant,
                          labelStyle: TextStyle(
                            fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                            color: isSel ? Colors.white : AppColors.textPrimary,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: regController,
                      decoration: const InputDecoration(
                        labelText: 'Matrícula (opcional)',
                        helperText: 'Em branco, o sistema cria um identificador.',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: cargoController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Cargo (opcional)'),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorText!,
                        style: const TextStyle(fontSize: 13, color: AppColors.rejected, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: saving ? null : save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: Text(saving ? 'Salvando...' : 'Adicionar'),
              ),
            ],
          );
        },
      ),
    );

    if (added == null || !mounted) return;
    await _loadEmployees();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${added['name']} adicionado(a) à lista.'),
        backgroundColor: AppColors.approved,
      ),
    );
  }

  /// Edição, pelo RH, de quem está fora da folha: nome, festa e a resposta do convite.
  Future<void> _showEditManualEmployeeDialog(_EmployeeRsvpEntry entry) async {
    final rsvp = entry.rsvp;
    final nameController = TextEditingController(text: entry.name);
    final companionController = TextEditingController(text: rsvp?.companionName ?? '');
    final phoneController = TextEditingController(text: rsvp?.phone ?? '');
    final reasonController = TextEditingController(text: rsvp?.notAttendingReason ?? '');
    String unitGroup = entry.unitGroup;
    String status = rsvp == null ? 'pendente' : (rsvp.isAttending ? 'vai' : 'nao');
    bool hasCompanion = rsvp?.hasCompanion ?? false;
    int children = rsvp?.childrenCount ?? 0;
    bool verified = !entry.isSelfRegistered;
    String? errorText;
    bool saving = false;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> save() async {
            final name = nameController.text.trim();
            if (name.length < 3) {
              setDialogState(() => errorText = 'Informe o nome.');
              return;
            }
            if (status == 'vai' && hasCompanion && companionController.text.trim().isEmpty) {
              setDialogState(() => errorText = 'Informe o nome do acompanhante.');
              return;
            }
            setDialogState(() {
              saving = true;
              errorText = null;
            });
            try {
              await _employeeService.updateExtraEmployee(
                entry.registration,
                name: name,
                unitGroup: unitGroup,
                selfRegistered: !verified,
              );
              // "Não respondeu" não apaga uma resposta já registrada; só deixa de alterá-la.
              if (status != 'pendente') {
                final attending = status == 'vai';
                await _rsvpService.submitRsvp(
                  EventRsvpModel(
                    id: entry.registration,
                    registration: entry.registration,
                    name: name.replaceAll(RegExp(r'\s+'), ' '),
                    cargo: entry.cargo,
                    sector: entry.sector,
                    unit: 'Fazenda $unitGroup',
                    isAttending: attending,
                    notAttendingReason: attending ? null : reasonController.text.trim(),
                    hasCompanion: attending && hasCompanion,
                    companionName: attending && hasCompanion ? companionController.text.trim() : null,
                    childrenCount: attending ? children : 0,
                    dietaryRestrictions: attending ? rsvp?.dietaryRestrictions : null,
                    phone: phoneController.text.trim(),
                    confirmedAt: rsvp?.confirmedAt,
                  ),
                );
              } else if (rsvp != null && (rsvp.name != name || rsvp.unit != 'Fazenda $unitGroup')) {
                await _rsvpService.submitRsvp(rsvp.copyWith(name: name, unit: 'Fazenda $unitGroup'));
              }
              if (dialogContext.mounted) Navigator.of(dialogContext).pop(true);
            } catch (e) {
              setDialogState(() {
                saving = false;
                errorText = e is TimeoutException
                    ? 'Não foi possível salvar agora. Verifique a internet e tente de novo.'
                    : 'Erro ao salvar: $e';
              });
            }
          }

          Widget choice(String value, String label, String current, ValueChanged<String> onPick) {
            final isSel = current == value;
            return ChoiceChip(
              label: Text(label),
              selected: isSel,
              onSelected: (_) => setDialogState(() => onPick(value)),
              selectedColor: AppColors.primary,
              backgroundColor: AppColors.surfaceVariant,
              labelStyle: TextStyle(
                fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                color: isSel ? Colors.white : AppColors.textPrimary,
              ),
            );
          }

          const labelStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary);

          return AlertDialog(
            title: const Text('Editar informações'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Nome completo'),
                    ),
                    const SizedBox(height: 14),
                    const Text('Festa', style: labelStyle),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        choice('Pedra', 'Fazenda Pedra', unitGroup, (v) => unitGroup = v),
                        choice('Vertente', 'Fazenda Vertente', unitGroup, (v) => unitGroup = v),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text('Presença', style: labelStyle),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (rsvp == null) choice('pendente', 'Não respondeu', status, (v) => status = v),
                        choice('vai', 'Vai', status, (v) => status = v),
                        choice('nao', 'Não vai', status, (v) => status = v),
                      ],
                    ),
                    if (status == 'vai') ...[
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Leva acompanhante', style: TextStyle(fontSize: 14)),
                        value: hasCompanion,
                        onChanged: (v) => setDialogState(() => hasCompanion = v),
                      ),
                      if (hasCompanion)
                        TextField(
                          controller: companionController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(labelText: 'Nome do acompanhante'),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Expanded(child: Text('Crianças', style: TextStyle(fontSize: 14))),
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline_rounded),
                            onPressed: children > 0 ? () => setDialogState(() => children--) : null,
                          ),
                          SizedBox(
                            width: 28,
                            child: Text(
                              '$children',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline_rounded),
                            onPressed: children < 10 ? () => setDialogState(() => children++) : null,
                          ),
                        ],
                      ),
                    ],
                    if (status == 'nao') ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: reasonController,
                        decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
                      ),
                    ],
                    if (status != 'pendente') ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Telefone (opcional)'),
                      ),
                    ],
                    const SizedBox(height: 6),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text('Cadastro conferido pelo RH', style: TextStyle(fontSize: 14)),
                      subtitle: const Text(
                        'Marcado, a pessoa sai da aba "Sem cadastro".',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: verified,
                      onChanged: (v) => setDialogState(() => verified = v ?? false),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorText!,
                        style: const TextStyle(fontSize: 13, color: AppColors.rejected, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: saving ? null : save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: Text(saving ? 'Salvando...' : 'Salvar'),
              ),
            ],
          );
        },
      ),
    );

    if (saved != true || !mounted) return;
    await _loadEmployees();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Informações atualizadas.'), backgroundColor: AppColors.approved),
    );
  }

  /// Exclui qualquer pessoa da lista: sai da busca e do painel, e a resposta
  /// (se houver) é apagada. Quem é da folha pode ser restaurado depois.
  Future<void> _confirmDeleteEntry(_EmployeeRsvpEntry entry) async {
    final fromPayroll = !entry.isManual && !entry.isOrphan;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir da lista?'),
        content: Text(
          '${entry.name} sai da busca da tela de confirmação e deste painel'
          '${entry.hasResponded ? ', e a resposta já registrada é apagada' : ''}.'
          '${fromPayroll ? '\n\nO nome pode ser restaurado depois em "Excluídos", mas a resposta apagada não volta.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.rejected),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      // Primeiro tira o nome da lista; só depois apaga a resposta.
      if (entry.isManual) {
        await _employeeService.removeExtraEmployee(entry.registration);
      } else if (fromPayroll) {
        await _employeeService.hideEmployee(entry.registration, entry.name);
      }
      if (entry.hasResponded) {
        await _rsvpService.deleteRsvp(entry.rsvp!.id).timeout(const Duration(seconds: 20));
      }
      await _loadEmployees();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${entry.name} excluído(a) da lista.'), backgroundColor: AppColors.approved),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível excluir: $e'), backgroundColor: AppColors.rejected),
      );
    }
  }

  /// Lista os colaboradores da folha excluídos pelo RH, com opção de restaurar.
  Future<void> _showHiddenEmployeesDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final items = _hiddenEmployees.entries.toList()
            ..sort((a, b) => _normalizeText(a.value).compareTo(_normalizeText(b.value)));
          return AlertDialog(
            title: const Text('Excluídos da lista'),
            content: SizedBox(
              width: 420,
              child: items.isEmpty
                  ? const Text('Ninguém excluído.')
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final item in items)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(item.value, style: const TextStyle(fontSize: 14)),
                            subtitle: Text('Mat: ${item.key}', style: const TextStyle(fontSize: 12)),
                            trailing: TextButton(
                              onPressed: () async {
                                try {
                                  await _employeeService.unhideEmployee(item.key);
                                  await _loadEmployees();
                                } catch (e) {
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Não foi possível restaurar: $e'),
                                      backgroundColor: AppColors.rejected,
                                    ),
                                  );
                                }
                                if (dialogContext.mounted) setDialogState(() {});
                              },
                              child: const Text('Restaurar'),
                            ),
                          ),
                      ],
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Fechar'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _exportSummaryToClipboard(List<_EmployeeRsvpEntry> entries) {
    final confirmed = entries.where((e) => e.isAttending).toList();
    final declined = entries.where((e) => e.isDeclined).toList();
    final pending = entries.where((e) => e.isPending).toList();

    final companions = confirmed.where((e) => e.rsvp!.hasCompanion).length;
    final children = confirmed.fold<int>(0, (sum, e) => sum + e.rsvp!.childrenCount);
    final totalPeople = confirmed.length + companions + children;

    final pedraAll = entries.where((e) => e.unitGroup == 'Pedra').toList();
    final vertenteAll = entries.where((e) => e.unitGroup == 'Vertente').toList();

    final buffer = StringBuffer();
    buffer.writeln('====================================');
    buffer.writeln('📊 RESUMO DA CONFRATERNIZAÇÃO 2026');
    buffer.writeln('====================================');
    buffer.writeln('Data do Relatório: ${DateFormat("dd/MM/yyyy HH:mm").format(DateTime.now())}');
    buffer.writeln('Total de Colaboradores na Folha: ${entries.length}');
    buffer.writeln('');
    buffer.writeln('👥 STATUS GERAL:');
    buffer.writeln('• Confirmaram que VÃO: ${confirmed.length}');
    buffer.writeln('• Confirmaram que NÃO VÃO: ${declined.length}');
    buffer.writeln('• Ainda NÃO CONFIRMARAM: ${pending.length}');
    buffer.writeln('• Acompanhantes (Adultos): $companions');
    buffer.writeln('• Crianças / Dependentes: $children');
    buffer.writeln('➡️ TOTAL ESTIMADO NO EVENTO: $totalPeople pessoas');
    buffer.writeln('');
    buffer.writeln('🏡 POR UNIDADE:');
    buffer.writeln(
      '• Unidade Pedra (${pedraAll.length}): ${pedraAll.where((e) => e.isAttending).length} vão | ${pedraAll.where((e) => e.isDeclined).length} não vão | ${pedraAll.where((e) => e.isPending).length} pendentes',
    );
    buffer.writeln(
      '• Unidade Vertente (${vertenteAll.length}): ${vertenteAll.where((e) => e.isAttending).length} vão | ${vertenteAll.where((e) => e.isDeclined).length} não vão | ${vertenteAll.where((e) => e.isPending).length} pendentes',
    );
    buffer.writeln('');
    buffer.writeln('🥗 ALIMENTAÇÃO ESPECIAL:');
    final dietary = confirmed.where(
      (e) => e.rsvp!.dietaryRestrictions != null && e.rsvp!.dietaryRestrictions != 'Nenhuma',
    );
    if (dietary.isEmpty) {
      buffer.writeln('• Nenhuma restrição alimentar informada');
    } else {
      for (final e in dietary) {
        buffer.writeln('• ${e.name} (${e.unit}): ${e.rsvp!.dietaryRestrictions}');
      }
    }
    buffer.writeln('====================================');

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Resumo copiado para a área de transferência! Pronto para enviar no WhatsApp ou e-mail.'),
        backgroundColor: AppColors.approved,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = _isLoadingEmployees || _isLoadingRsvps;

    final confirmedEntries = _allEntries.where((e) => e.isAttending).toList();
    final declinedEntries = _allEntries.where((e) => e.isDeclined).toList();
    final pendingEntries = _allEntries.where((e) => e.isPending).toList();

    final companions = confirmedEntries.where((e) => e.rsvp!.hasCompanion).length;
    final children = confirmedEntries.fold<int>(0, (sum, e) => sum + e.rsvp!.childrenCount);
    final totalHeadcount = confirmedEntries.length + companions + children;

    final totalPedra = _allEntries.where((e) => e.unitGroup == 'Pedra').length;
    final totalVertente = _allEntries.where((e) => e.unitGroup == 'Vertente').length;

    final normalizedQuery = _searchQuery.isNotEmpty ? _normalizeText(_searchQuery) : '';

    final filtered = _allEntries.where((e) {
      if (_selectedUnitFilter != 'Todas' && e.unitGroup != _selectedUnitFilter) {
        return false;
      }

      if (_selectedStatusFilter == 'Confirmados' && !e.isAttending) return false;
      if (_selectedStatusFilter == 'Não Vão' && !e.isDeclined) return false;
      if (_selectedStatusFilter == 'Não Confirmaram' && !e.isPending) return false;
      if (_selectedStatusFilter == 'Sem cadastro' && !e.isSelfRegistered) return false;

      if (normalizedQuery.isNotEmpty && !e.searchIndex.contains(normalizedQuery)) {
        return false;
      }

      return true;
    }).toList();

    final pedraFiltered = filtered.where((e) => e.unitGroup == 'Pedra').toList();
    final vertenteFiltered = filtered.where((e) => e.unitGroup == 'Vertente').toList();

    final showPedraSection = _selectedUnitFilter == 'Todas' || _selectedUnitFilter == 'Pedra';
    final showVertenteSection = _selectedUnitFilter == 'Todas' || _selectedUnitFilter == 'Vertente';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Painel da Organização (RH)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: 'Copiar Resumo Consolidado',
            onPressed: isLoading ? null : () => _exportSummaryToClipboard(_allEntries),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                // TOPO: Métricas, botão exportar e filtros
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final isWide = constraints.maxWidth >= 900;
                            final cards = [
                              _buildMetricCard(
                                'Confirmados (Vão)',
                                '${confirmedEntries.length}',
                                'de ${_allEntries.length} colaboradores',
                                AppColors.approved,
                                AppColors.approvedLight,
                                Icons.check_circle_outline_rounded,
                              ),
                              _buildMetricCard(
                                'Não Comparecerão',
                                '${declinedEntries.length}',
                                'Recusas registradas',
                                AppColors.rejected,
                                AppColors.rejectedLight,
                                Icons.cancel_outlined,
                              ),
                              _buildMetricCard(
                                'Não Confirmaram',
                                '${pendingEntries.length}',
                                'Aguardando resposta',
                                AppColors.pending,
                                AppColors.pendingLight,
                                Icons.hourglass_empty_rounded,
                              ),
                              _buildMetricCard(
                                'TOTAL GERAL',
                                '$totalHeadcount',
                                'Buffet ($companions acomp. • $children cr.)',
                                AppColors.primaryDark,
                                AppColors.primaryContainer.withValues(alpha: 0.65),
                                Icons.restaurant_rounded,
                              ),
                            ];

                            final crossAxisCount = isWide ? 4 : 2;
                            final rows = <Widget>[];
                            for (var i = 0; i < cards.length; i += crossAxisCount) {
                              final rowChildren = <Widget>[];
                              for (var j = 0; j < crossAxisCount; j++) {
                                if (j > 0) rowChildren.add(const SizedBox(width: 10));
                                if (i + j < cards.length) {
                                  rowChildren.add(Expanded(child: cards[i + j]));
                                } else {
                                  rowChildren.add(const Expanded(child: SizedBox.shrink()));
                                }
                              }
                              if (i > 0) rows.add(const SizedBox(height: 10));
                              rows.add(Row(children: rowChildren));
                            }
                            return Column(children: rows);
                          },
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () => _exportSummaryToClipboard(_allEntries),
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: const Text('Copiar Relatório Completo para WhatsApp / RH'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _showAddEmployeeDialog,
                          icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                          label: const Text('Adicionar funcionário'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,
                            side: const BorderSide(color: AppColors.primary),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _searchController,
                          onChanged: (val) => setState(() => _searchQuery = val.trim()),
                          decoration: InputDecoration(
                            hintText: 'Buscar funcionário por nome, matrícula, cargo ou unidade...',
                            prefixIcon: const Icon(Icons.search_rounded, size: 20),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildUnitChip('Todas', 'Todas as Unidades (${_allEntries.length})'),
                              const SizedBox(width: 6),
                              _buildUnitChip('Pedra', 'Unidade Pedra ($totalPedra)'),
                              const SizedBox(width: 6),
                              _buildUnitChip('Vertente', 'Unidade Vertente ($totalVertente)'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              ('Todos', 'Todos (${_allEntries.length})'),
                              ('Confirmados', 'Vão (${confirmedEntries.length})'),
                              ('Não Vão', 'Não Vão (${declinedEntries.length})'),
                              ('Não Confirmaram', 'Não Confirmaram (${pendingEntries.length})'),
                              (
                                'Sem cadastro',
                                'Sem cadastro (${_allEntries.where((e) => e.isSelfRegistered).length})',
                              ),
                            ].map((item) {
                              final key = item.$1;
                              final label = item.$2;
                              final isSel = _selectedStatusFilter == key;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(label),
                                  selected: isSel,
                                  onSelected: (selected) {
                                    if (selected) setState(() => _selectedStatusFilter = key);
                                  },
                                  selectedColor: AppColors.primary,
                                  backgroundColor: AppColors.surfaceVariant,
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                    color: isSel ? Colors.white : AppColors.textPrimary,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Lista de Funcionários — Ordem Alfabética (${filtered.length})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                            if (_hiddenEmployees.isNotEmpty)
                              TextButton.icon(
                                onPressed: _showHiddenEmployeesDialog,
                                icon: const Icon(Icons.restore_rounded, size: 18),
                                label: Text('Excluídos (${_hiddenEmployees.length})'),
                                style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                if (filtered.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 30, horizontal: 16),
                      child: Center(
                        child: Text(
                          'Nenhum funcionário encontrado com os filtros selecionados.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  )
                else ...[
                  // SEÇÃO UNIDADE PEDRA (renderização preguiçosa/virtualizada via SliverList.builder)
                  if (showPedraSection && pedraFiltered.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: _buildUnitHeader(
                          title: 'Unidade Pedra',
                          entries: pedraFiltered,
                          isExpanded: _isPedraExpanded,
                          onToggle: () => setState(() => _isPedraExpanded = !_isPedraExpanded),
                        ),
                      ),
                    ),
                    if (_isPedraExpanded)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        sliver: SliverList.builder(
                          itemCount: pedraFiltered.length,
                          itemBuilder: (context, index) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _buildEmployeeCard(pedraFiltered[index]),
                          ),
                        ),
                      ),
                  ],

                  // SEÇÃO UNIDADE VERTENTE (renderização preguiçosa/virtualizada via SliverList.builder)
                  if (showVertenteSection && vertenteFiltered.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: _buildUnitHeader(
                          title: 'Unidade Vertente',
                          entries: vertenteFiltered,
                          isExpanded: _isVertenteExpanded,
                          onToggle: () => setState(() => _isVertenteExpanded = !_isVertenteExpanded),
                        ),
                      ),
                    ),
                    if (_isVertenteExpanded)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        sliver: SliverList.builder(
                          itemCount: vertenteFiltered.length,
                          itemBuilder: (context, index) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _buildEmployeeCard(vertenteFiltered[index]),
                          ),
                        ),
                      ),
                  ],
                ],
              ],
            ),
    );
  }

  Widget _buildUnitChip(String value, String label) {
    final isSel = _selectedUnitFilter == value;
    return ChoiceChip(
      avatar: Icon(
        Icons.location_city_rounded,
        size: 16,
        color: isSel ? Colors.white : AppColors.primaryDark,
      ),
      label: Text(label),
      selected: isSel,
      onSelected: (selected) {
        if (selected) setState(() => _selectedUnitFilter = value);
      },
      selectedColor: AppColors.primaryDark,
      backgroundColor: AppColors.primaryContainer.withValues(alpha: 0.45),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: isSel ? Colors.white : AppColors.primaryDark,
      ),
    );
  }

  Widget _buildUnitHeader({
    required String title,
    required List<_EmployeeRsvpEntry> entries,
    required bool isExpanded,
    required VoidCallback onToggle,
  }) {
    final goingCount = entries.where((e) => e.isAttending).length;
    final declinedCount = entries.where((e) => e.isDeclined).length;
    final pendingCount = entries.where((e) => e.isPending).length;

    return Material(
      color: AppColors.primaryDark.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.agriculture_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$title (${entries.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _buildMiniStatPill('$goingCount vão', AppColors.approved, AppColors.approvedLight),
                        _buildMiniStatPill('$declinedCount não vão', AppColors.rejected, AppColors.rejectedLight),
                        _buildMiniStatPill('$pendingCount pendentes', AppColors.pending, AppColors.pendingLight),
                      ],
                    ),
                  ],
                ),
              ),
              AnimatedRotation(
                turns: isExpanded ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.primaryDark, size: 26),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniStatPill(String text, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: textColor),
      ),
    );
  }

  Widget _buildEmployeeCard(_EmployeeRsvpEntry entry) {
    final rsvp = entry.rsvp;

    final Color statusColor;
    final Color statusBg;
    final IconData statusIcon;
    final String statusLabel;

    if (entry.isAttending) {
      statusColor = AppColors.approved;
      statusBg = AppColors.approvedLight;
      statusIcon = Icons.check_circle_rounded;
      statusLabel = 'Confirmou • Vai';
    } else if (entry.isDeclined) {
      statusColor = AppColors.rejected;
      statusBg = AppColors.rejectedLight;
      statusIcon = Icons.cancel_rounded;
      statusLabel = 'Confirmou • Não vai';
    } else {
      statusColor = AppColors.pending;
      statusBg = AppColors.pendingLight;
      statusIcon = Icons.hourglass_top_rounded;
      statusLabel = 'Não confirmou';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: statusColor.withValues(alpha: entry.isPending ? 0.25 : 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: statusBg,
                child: Icon(statusIcon, color: statusColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          entry.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        'Mat: ${entry.registration}',
                        if (entry.cargo.isNotEmpty) entry.cargo,
                        if (entry.isSelfRegistered)
                          'sem cadastro'
                        else if (entry.isManual)
                          'adicionado pelo RH',
                      ].join(' • '),
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    Text(
                      entry.unit,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                    ),
                  ],
                ),
              ),
              if (entry.isManual)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  color: AppColors.primaryDark,
                  tooltip: 'Editar informações',
                  onPressed: () => _showEditManualEmployeeDialog(entry),
                ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppColors.textSecondary,
                tooltip: 'Excluir da lista',
                onPressed: () => _confirmDeleteEntry(entry),
              ),
            ],
          ),
          if (rsvp != null) ...[
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            if (rsvp.isAttending) ...[
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.people_alt_outlined, size: 15, color: AppColors.textSecondary),
                      const SizedBox(width: 5),
                      Text(
                        rsvp.hasCompanion
                            ? 'Acomp.: ${rsvp.companionName ?? "Sim"}${rsvp.childrenCount > 0 ? " + ${rsvp.childrenCount} cr." : ""}'
                            : (rsvp.childrenCount > 0 ? '${rsvp.childrenCount} crianças' : 'Sem acompanhantes'),
                        style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  if (rsvp.dietaryRestrictions != null && rsvp.dietaryRestrictions != 'Nenhuma')
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.restaurant_menu_rounded, size: 15, color: AppColors.pending),
                        const SizedBox(width: 5),
                        Text(
                          'Alimentação: ${rsvp.dietaryRestrictions}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.pending),
                        ),
                      ],
                    ),
                  if (rsvp.phone != null && rsvp.phone!.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.phone_outlined, size: 15, color: AppColors.textSecondary),
                        const SizedBox(width: 5),
                        Text(
                          rsvp.phone!,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 15, color: AppColors.rejected),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      rsvp.notAttendingReason?.isNotEmpty ?? false
                          ? 'Motivo: ${rsvp.notAttendingReason}'
                          : 'Não comparecerá (sem motivo informado)',
                      style: const TextStyle(fontSize: 12, color: AppColors.rejected),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildMetricCard(
    String label,
    String value,
    String subtitle,
    Color color,
    Color bgColor,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 18, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
