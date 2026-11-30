import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/models/overtime_request_model.dart';
import '../../../data/models/time_clock_record_model.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/overtime_service.dart';
import '../../../data/services/time_clock_service.dart';

class TimeClockAuditScreen extends StatefulWidget {
  final UserProfileModel? currentUserProfile;

  const TimeClockAuditScreen({
    super.key,
    this.currentUserProfile,
  });

  @override
  State<TimeClockAuditScreen> createState() => _TimeClockAuditScreenState();
}

class _TimeClockAuditScreenState extends State<TimeClockAuditScreen> {
  final _timeClockService = TimeClockService();
  final _overtimeService = OvertimeService();

  List<TimeClockEmployeeSummary> _allClockSummaries = [];
  List<OvertimeRequestModel> _appApprovedRequests = [];
  bool _isLoading = false;
  bool _isPublishing = false;
  String _currentLoadedSource = '';
  TimeClockBatchModel? _activeCloudBatch;
  StreamSubscription<TimeClockBatchModel?>? _batchSubscription;

  String _selectedUnit = 'Todas';
  late String _selectedDepartment;

  bool get _isAdmin => widget.currentUserProfile?.isAdmin == true;
  bool get _isManager => widget.currentUserProfile?.isManager == true;

  bool get _isCurrentBatchPublished {
    if (_activeCloudBatch == null) return false;
    return _activeCloudBatch!.sourceName == _currentLoadedSource &&
        _activeCloudBatch!.totalEmployees == _allClockSummaries.length;
  }

  @override
  void initState() {
    super.initState();
    _initDepartmentFilter();
    _loadFromCache();
    _loadAppApprovedRequests();

    // Sincroniza em tempo real com o cache compartilhado do TimeClockService
    _timeClockService.summariesNotifier.addListener(_onSummariesChanged);
    _timeClockService.sourceNameNotifier.addListener(_onSourceNameChanged);

    // Escuta publicação do RH em tempo real via Cloud Firestore
    _batchSubscription = _timeClockService.streamLatestBatch().listen(_onBatchReceived);

    // Se o cache local estiver vazio, busca proativamente da nuvem
    if (!_timeClockService.hasCachedData) {
      _timeClockService.getLatestBatchFromFirestore().then((batch) {
        if (mounted && batch != null) {
          setState(() {
            _activeCloudBatch = batch;
            _allClockSummaries = batch.summaries;
            _currentLoadedSource = batch.sourceName;
          });
        }
      });
    } else {
      _activeCloudBatch = _timeClockService.cachedBatch;
    }
  }

  void _onBatchReceived(TimeClockBatchModel? batch) {
    if (mounted) {
      setState(() {
        _activeCloudBatch = batch;
        if (batch != null && (_allClockSummaries.isEmpty || !_isAdmin)) {
          _allClockSummaries = batch.summaries;
          _currentLoadedSource = batch.sourceName;
        }
      });
    }
  }

  void _initDepartmentFilter() {
    if (_isManager && !_isAdmin) {
      _selectedDepartment = widget.currentUserProfile?.department ?? 'Geral';
    } else {
      _selectedDepartment = 'Todos';
    }
  }

  void _loadFromCache() {
    if (_timeClockService.hasCachedData) {
      _allClockSummaries = _timeClockService.cachedSummaries;
      _currentLoadedSource = _timeClockService.cachedSourceName;
    }
  }

  void _onSummariesChanged() {
    if (mounted) {
      setState(() {
        _allClockSummaries = _timeClockService.cachedSummaries;
      });
    }
  }

  void _onSourceNameChanged() {
    if (mounted) {
      setState(() {
        _currentLoadedSource = _timeClockService.cachedSourceName;
      });
    }
  }

  @override
  void didUpdateWidget(covariant TimeClockAuditScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUserProfile?.department != widget.currentUserProfile?.department ||
        oldWidget.currentUserProfile?.role != widget.currentUserProfile?.role) {
      setState(() {
        _initDepartmentFilter();
      });
    }
  }

  @override
  void dispose() {
    _batchSubscription?.cancel();
    _timeClockService.summariesNotifier.removeListener(_onSummariesChanged);
    _timeClockService.sourceNameNotifier.removeListener(_onSourceNameChanged);
    super.dispose();
  }

  Future<void> _publishToCloud() async {
    if (!_isAdmin) return;
    if (_allClockSummaries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhum dado carregado para publicar.'),
          backgroundColor: AppColors.pending,
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.cloud_upload_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Publicar Apuração aos Gestores?'),
          ],
        ),
        content: Text(
          'Esta ação salvará no banco oficial as informações de ${_allClockSummaries.length} colaboradores apurados no ponto.\n\n'
          'Todos os gestores de setor terão acesso imediato aos colaboradores de suas respectivas áreas para auditoria e justificativas.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            child: const Text('Confirmar e Publicar'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isPublishing = true);
    try {
      final batch = TimeClockBatchModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        period: '08/2026',
        sourceName: _currentLoadedSource,
        uploadedBy: widget.currentUserProfile?.name ?? 'Admin / RH',
        uploadedByEmail: widget.currentUserProfile?.email ?? '',
        uploadedAt: DateTime.now(),
        totalEmployees: _allClockSummaries.length,
        summaries: _allClockSummaries,
      );

      await _timeClockService.publishBatchToFirestore(batch);

      if (mounted) {
        setState(() {
          _activeCloudBatch = batch;
          _isPublishing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Apuração (${batch.totalEmployees} colaboradores) publicada com sucesso no banco para os gestores!'),
            backgroundColor: AppColors.approved,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isPublishing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao publicar: $e'), backgroundColor: AppColors.rejected),
        );
      }
    }
  }

  Future<void> _syncFromCloud() async {
    setState(() => _isLoading = true);
    try {
      final batch = await _timeClockService.getLatestBatchFromFirestore();
      if (mounted) {
        setState(() {
          _isLoading = false;
          _activeCloudBatch = batch;
          if (batch != null) {
            _allClockSummaries = batch.summaries;
            _currentLoadedSource = batch.sourceName;
          }
        });
        if (batch != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Apuração de ${batch.sourceName} carregada do RH com sucesso!'),
              backgroundColor: AppColors.approved,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Nenhuma apuração de ponto encontrada na nuvem. Aguardando publicação do RH.'),
              backgroundColor: AppColors.pending,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao puxar dados: $e'), backgroundColor: AppColors.rejected),
        );
      }
    }
  }

  List<String> get _availableDepartments {
    final depts = <String>{'Todos', ...AppConstants.departments};
    for (final s in _allClockSummaries) {
      if (s.department.isNotEmpty && !depts.contains(s.department)) {
        depts.add(s.department);
      }
    }
    return depts.toList();
  }

  Future<void> _loadAppApprovedRequests() async {
    try {
      final reqs = await _overtimeService.getApprovedRequestsList();
      if (mounted) {
        setState(() => _appApprovedRequests = reqs);
      }
    } catch (_) {}
  }

  Future<void> _pickTxtFile() async {
    if (!_isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Apenas usuários Administrador / RH podem fazer upload de arquivos de ponto.'),
          backgroundColor: AppColors.rejected,
        ),
      );
      return;
    }

    try {
      setState(() => _isLoading = true);
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'TXT'],
      );

      if (files.isNotEmpty) {
        final file = files.first;
        String content = '';
        final bytes = await file.readAsBytes();
        try {
          content = utf8.decode(bytes);
        } catch (_) {
          content = latin1.decode(bytes);
        }

        if (content.isNotEmpty) {
          final summaries = await _timeClockService.parseTimeClockTxt(
            content,
            sourceName: file.name,
          );
          if (mounted) {
            setState(() {
              _allClockSummaries = summaries;
              _currentLoadedSource = file.name;
              _isLoading = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Arquivo ${file.name} carregado com ${summaries.length} colaboradores!'),
                backgroundColor: AppColors.approved,
              ),
            );
          }
          return;
        }
      }
      if (mounted) setState(() => _isLoading = false);
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar arquivo: $e'), backgroundColor: AppColors.rejected),
        );
      }
    }
  }

  Future<void> _loadSampleData({required bool isPedra}) async {
    if (!_isAdmin) return;
    setState(() => _isLoading = true);
    final text = await _timeClockService.loadSampleAugustTxt(isPedra: isPedra);
    final source = isPedra ? 'Fazenda Pedra (08/2026)' : 'Fazenda Vertente (08/2026)';
    final summaries = await _timeClockService.parseTimeClockTxt(text, sourceName: source);

    if (mounted) {
      setState(() {
        _allClockSummaries = summaries;
        _currentLoadedSource = source;
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dados de $_currentLoadedSource carregados com sucesso!'),
          backgroundColor: AppColors.approved,
        ),
      );
    }
  }

  Future<void> _loadBothSamplesCombined() async {
    if (!_isAdmin) return;
    setState(() => _isLoading = true);
    final textPedra = await _timeClockService.loadSampleAugustTxt(isPedra: true);
    final textVertente = await _timeClockService.loadSampleAugustTxt(isPedra: false);
    final combinedText = '$textPedra\n$textVertente';
    const source = 'Consolidado Pedra & Vertente (08/2026)';

    final summaries = await _timeClockService.parseTimeClockTxt(combinedText, sourceName: source);
    if (mounted) {
      setState(() {
        _allClockSummaries = summaries;
        _currentLoadedSource = source;
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${summaries.length} colaboradores carregados no consolidado!'),
          backgroundColor: AppColors.approved,
        ),
      );
    }
  }

  void _showDisciplinaryNoticeModal(DiscrepancyAuditItem item) {
    final managerName = widget.currentUserProfile?.name ?? 'Gestor do Setor';
    final noticeText = item.generateDisciplinaryNotice(
      managerName: managerName,
      companyName: item.employee.unit,
      period: 'Agosto / 2026',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.rejected, size: 24),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Notificação de Advertência Disciplinar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        content: SizedBox(
          width: 580,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SelectableText(
                    noticeText,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: noticeText));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Minuta de advertência copiada para a área de transferência!'),
                  backgroundColor: AppColors.approved,
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copiar Minuta'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          ),
        ],
      ),
    );
  }

  void _showJustificationModal(DiscrepancyAuditItem item) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Justificar Excesso de ${item.employee.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Excesso apurado no ponto: +${item.formattedDiscrepancy}',
              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.rejected),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Motivo Operacional / Justificativa',
                hintText: 'Ex: Socorro de emergência mecânica na lavoura...',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Justificativa para ${item.employee.name} registrada pelo gestor.'),
                  backgroundColor: AppColors.approved,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.approved),
            child: const Text('Gravar Justificativa'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auditItems = _timeClockService.crossReferenceAudit(
      clockSummaries: _allClockSummaries,
      appApprovedRequests: _appApprovedRequests,
      departmentFilter: _selectedDepartment,
      unitFilter: _selectedUnit,
    );

    final excessItems = auditItems.where((i) => i.isExcess).toList();
    final compliantItems = auditItems.where((i) => i.isCompliant).toList();

    int totalExcessMinutes = 0;
    for (final it in excessItems) {
      totalExcessMinutes += it.discrepancyMinutes;
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Auditoria & Cruzamento de Ponto'),
          actions: [
            if (_isAdmin) ...[
              if (_allClockSummaries.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.cloud_upload_rounded),
                  tooltip: 'Publicar para os Gestores',
                  onPressed: _isPublishing ? null : _publishToCloud,
                ),
              IconButton(
                icon: const Icon(Icons.upload_file_rounded),
                tooltip: 'Carregar Arquivo .TXT do Ponto',
                onPressed: _pickTxtFile,
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded),
                tooltip: 'Opções e Amostras',
                onSelected: (val) {
                  if (val == 'pedra') _loadSampleData(isPedra: true);
                  if (val == 'vertente') _loadSampleData(isPedra: false);
                  if (val == 'ambas') _loadBothSamplesCombined();
                  if (val == 'publicar') _publishToCloud();
                  if (val == 'sync') _syncFromCloud();
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(
                    value: 'pedra',
                    child: Text('Carregar Fazenda Pedra (08/2026)'),
                  ),
                  const PopupMenuItem(
                    value: 'vertente',
                    child: Text('Carregar Fazenda Vertente (08/2026)'),
                  ),
                  const PopupMenuItem(
                    value: 'ambas',
                    child: Text('Carregar Consolidado (Pedra + Vertente)'),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'sync',
                    child: Row(
                      children: [
                        Icon(Icons.cloud_download_rounded, size: 16),
                        SizedBox(width: 8),
                        Text('Puxar da Nuvem (Firestore)'),
                      ],
                    ),
                  ),
                  if (_allClockSummaries.isNotEmpty)
                    const PopupMenuItem(
                      value: 'publicar',
                      child: Row(
                        children: [
                          Icon(Icons.cloud_upload_rounded, color: AppColors.primary, size: 16),
                          SizedBox(width: 8),
                          Text('Publicar para Gestores', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                ],
              ),
            ] else ...[
              // GESTOR: Apenas puxar/sincronizar dados oficiais publicados pelo RH
              IconButton(
                icon: const Icon(Icons.sync_rounded),
                tooltip: 'Puxar Dados do RH',
                onPressed: _isLoading ? null : _syncFromCloud,
              ),
            ],
          ],
          bottom: TabBar(
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: const Color(0xFFC0C4B7),
            labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            tabs: [
              Tab(
                icon: Badge(
                  isLabelVisible: excessItems.isNotEmpty,
                  backgroundColor: AppColors.rejected,
                  label: Text('${excessItems.length}'),
                  child: const Icon(Icons.error_outline_rounded),
                ),
                text: 'Excessos / Infrações',
              ),
              Tab(
                icon: Badge(
                  isLabelVisible: compliantItems.isNotEmpty,
                  backgroundColor: AppColors.approved,
                  label: Text('${compliantItems.length}'),
                  child: const Icon(Icons.check_circle_outline_rounded),
                ),
                text: 'Conformes',
              ),
              const Tab(
                icon: Icon(Icons.table_chart_rounded),
                text: 'Visão Geral',
              ),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _allClockSummaries.isEmpty
                ? _buildEmptyState()
                : Column(
                    children: [
                      // Barra de Filtros e Fonte
                      _buildFilterBar(),

                      // Cards de Métricas
                      _buildKpiCards(
                        totalColabs: auditItems.length,
                        excessCount: excessItems.length,
                        compliantCount: compliantItems.length,
                        excessMinutes: totalExcessMinutes,
                      ),

                      // Listas
                      Expanded(
                        child: TabBarView(
                          children: [
                            // Tab 1: Excessos Não Autorizados
                            _buildExcessTab(excessItems),

                            // Tab 2: Conformes
                            _buildCompliantTab(compliantItems),

                            // Tab 3: Geral
                            _buildOverviewTab(auditItems),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildEmptyState() {
    if (!_isAdmin) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(
                  color: AppColors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  size: 64,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Aguardando Fechamento de Ponto do RH',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'O departamento de RH / Administração ainda não disponibilizou os dados do relógio de ponto para o setor $_selectedDepartment.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _syncFromCloud,
                icon: const Icon(Icons.sync_rounded),
                label: const Text('Puxar Informações do Relógio de Ponto (RH)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // ADMIN / RH
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: AppColors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.schedule_rounded,
                size: 64,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Auditoria & Cruzamento de Ponto (Painel RH)',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Importe o arquivo .TXT do relógio de ponto e publique no sistema para que os gestores de cada setor tenham acesso automático aos dados.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _pickTxtFile,
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text('Carregar Arquivo .TXT do Relógio de Ponto'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadBothSamplesCombined,
              icon: const Icon(Icons.flash_on_rounded),
              label: const Text('Carregar Amostras Oficiais (Pedra & Vertente 08/2026)'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _syncFromCloud,
              icon: const Icon(Icons.cloud_download_rounded, size: 18),
              label: const Text('Puxar Última Apuração Salva na Nuvem'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                !_isAdmin ? Icons.verified_user_rounded : Icons.source_rounded,
                size: 16,
                color: !_isAdmin ? AppColors.approved : AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  !_isAdmin
                      ? 'Fonte Oficial (RH): $_currentLoadedSource'
                      : 'Fonte: $_currentLoadedSource',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_isAdmin)
                TextButton.icon(
                  onPressed: _pickTxtFile,
                  icon: const Icon(Icons.sync_rounded, size: 16),
                  label: const Text('Trocar Arquivo', style: TextStyle(fontSize: 11)),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                )
              else
                TextButton.icon(
                  onPressed: _syncFromCloud,
                  icon: const Icon(Icons.sync_rounded, size: 16),
                  label: const Text('Sincronizar (RH)', style: TextStyle(fontSize: 11)),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                ),
            ],
          ),

          // Banner de publicação para Admin/RH
          if (_isAdmin) ...[
            Container(
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _isCurrentBatchPublished
                    ? AppColors.approvedLight.withValues(alpha: 0.15)
                    : AppColors.pendingLight.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _isCurrentBatchPublished ? AppColors.approved : AppColors.pending,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isCurrentBatchPublished ? Icons.cloud_done_rounded : Icons.cloud_upload_outlined,
                    size: 18,
                    color: _isCurrentBatchPublished ? AppColors.approved : AppColors.primaryDark,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _isCurrentBatchPublished
                          ? 'Publicado no banco para os Gestores (${_activeCloudBatch != null ? DateFormat('dd/MM HH:mm').format(_activeCloudBatch!.uploadedAt) : ''})'
                          : 'Rascunho não publicado. Publique para liberar o acesso aos gestores:',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _isCurrentBatchPublished ? AppColors.approved : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ElevatedButton.icon(
                    onPressed: _isPublishing ? null : _publishToCloud,
                    icon: _isPublishing
                        ? const SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.cloud_upload_rounded, size: 13),
                    label: Text(
                      _isCurrentBatchPublished ? 'Republicar' : 'Publicar',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isCurrentBatchPublished ? AppColors.approved : AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_activeCloudBatch != null) ...[
            Container(
              margin: const EdgeInsets.only(top: 4, bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.approvedLight.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded, size: 14, color: AppColors.approved),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Disponibilizado por ${_activeCloudBatch!.uploadedBy} em ${DateFormat('dd/MM/yyyy HH:mm').format(_activeCloudBatch!.uploadedAt)}',
                      style: const TextStyle(fontSize: 10, color: AppColors.approved, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 4),
          Row(
            children: [
              // Filtro de Fazenda
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedUnit,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Unidade / Fazenda',
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Todas', child: Text('Todas as Fazendas', style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(value: 'Fazenda Pedra', child: Text('Fazenda Pedra', style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(value: 'Fazenda Vertente', child: Text('Fazenda Vertente', style: TextStyle(fontSize: 12))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedUnit = v);
                  },
                ),
              ),
              const SizedBox(width: 8),

              // Filtro de Setor
              Expanded(
                child: _isManager && !_isAdmin
                    ? Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.primaryLight),
                        ),
                        child: Text(
                          _selectedDepartment,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                          overflow: TextOverflow.ellipsis,
                        ),
                      )
                    : DropdownButtonFormField<String>(
                        initialValue: _availableDepartments.contains(_selectedDepartment)
                            ? _selectedDepartment
                            : 'Todos',
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Setor / Departamento',
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(),
                        ),
                        items: _availableDepartments.map((dep) {
                          return DropdownMenuItem(value: dep, child: Text(dep, style: const TextStyle(fontSize: 12)));
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedDepartment = v);
                        },
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKpiCards({
    required int totalColabs,
    required int excessCount,
    required int compliantCount,
    required int excessMinutes,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _buildKpiCard(
            label: 'Apurados',
            value: '$totalColabs',
            color: AppColors.primary,
            icon: Icons.people_alt_outlined,
          ),
          const SizedBox(width: 8),
          _buildKpiCard(
            label: 'Conformes',
            value: '$compliantCount',
            color: AppColors.approved,
            icon: Icons.check_circle_outline,
          ),
          const SizedBox(width: 8),
          _buildKpiCard(
            label: 'Infrações',
            value: '$excessCount',
            color: AppColors.rejected,
            icon: Icons.warning_amber_rounded,
          ),
          const SizedBox(width: 8),
          _buildKpiCard(
            label: 'Excesso Total',
            value: DateTimeUtils.formatMinutes(excessMinutes),
            color: AppColors.pending,
            icon: Icons.timer_outlined,
          ),
        ],
      ),
    );
  }

  Widget _buildKpiCard({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExcessTab(List<DiscrepancyAuditItem> items) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle_rounded, size: 54, color: AppColors.approved),
            const SizedBox(height: 12),
            const Text(
              'Nenhum Excesso Não Autorizado!',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            const Text(
              'Todas as horas apuradas no relógio de ponto estão de acordo com o app.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.rejectedLight, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top header
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: AppColors.rejectedLight,
                      child: Text(
                        item.employee.name.isNotEmpty ? item.employee.name[0] : 'C',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.rejected),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.employee.name,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Matrícula: ${item.employee.registration} • ${item.employee.cargo}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.rejected,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '+${item.formattedDiscrepancy} EXCESSO',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),

                // Setor & Unidade
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Setor: ${item.employee.department}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                      ),
                    ),
                    Text(
                      item.employee.unit,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Horas no Ponto vs Horas Autorizadas
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('No Relógio de Ponto', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                            Text(
                              item.formattedClock,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.rejected),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.textSecondary),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('Autorizado no App', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                            Text(
                              item.formattedAuthorized,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.approved),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Botões de Ação do Gestor
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showJustificationModal(item),
                        icon: const Icon(Icons.note_alt_outlined, size: 15),
                        label: const Text('Justificar', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _showDisciplinaryNoticeModal(item),
                        icon: const Icon(Icons.warning_amber_rounded, size: 15),
                        label: const Text('Advertência', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.rejected,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompliantTab(List<DiscrepancyAuditItem> items) {
    if (items.isEmpty) {
      return const Center(child: Text('Nenhum colaborador conforme no filtro selecionado.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppColors.approvedLight,
              child: Icon(Icons.check, color: AppColors.approved, size: 18),
            ),
            title: Text(item.employee.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            subtitle: Text('Mat: ${item.employee.registration} • Ponto: ${item.formattedClock} | Autorizado: ${item.formattedAuthorized}', style: const TextStyle(fontSize: 11)),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.approvedLight,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text('Conforme', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.approved)),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOverviewTab(List<DiscrepancyAuditItem> items) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final it = items[index];
        final emp = it.employee;

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${emp.registration} - ${emp.name}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: it.isExcess ? AppColors.rejectedLight : AppColors.approvedLight,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        it.statusLabel,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: it.isExcess ? AppColors.rejected : AppColors.approved,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Setor: ${emp.department} (${emp.unit})', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    Text(
                      'Ponto: ${it.formattedClock}  |  App: ${it.formattedAuthorized}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: it.isExcess ? AppColors.rejected : AppColors.approved,
                      ),
                    ),
                  ],
                ),
                if (emp.he100NoturnaMinutes > 0 || emp.faltasMinutes > 0) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (emp.he100NoturnaMinutes > 0)
                        Text(
                          'H.E. Noturna: ${DateTimeUtils.formatMinutes(emp.he100NoturnaMinutes)}   ',
                          style: const TextStyle(fontSize: 10, color: AppColors.primary),
                        ),
                      if (emp.faltasMinutes > 0)
                        Text(
                          'Faltas: ${DateTimeUtils.formatMinutes(emp.faltasMinutes)}',
                          style: const TextStyle(fontSize: 10, color: AppColors.pending),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
