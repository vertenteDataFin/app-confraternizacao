import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_mob_alimento/core/constants/app_constants.dart';
import 'package:app_mob_alimento/core/theme/app_theme.dart';
import 'package:app_mob_alimento/data/models/overtime_request_model.dart';
import 'package:app_mob_alimento/ui/widgets/status_badge.dart';

void main() {
  group('OvertimeRequestModel Tests', () {
    test('Model calculates status flags correctly', () {
      final request = OvertimeRequestModel(
        id: 'test_123',
        requesterId: 'user_1',
        requesterName: 'Carlos Silva',
        requesterEmail: 'carlos@empresa.com',
        employeeName: 'Carlos Silva',
        employeeRegistration: '12345',
        department: 'Produção / Operações',
        date: '2026-08-24',
        startTime: '18:00',
        endTime: '22:00',
        totalMinutes: 240,
        overtimeType: AppConstants.type50,
        reason: 'Demanda urgente',
        status: AppConstants.statusPending,
        createdAt: DateTime(2026, 8, 24, 10, 0),
      );

      expect(request.isPending, isTrue);
      expect(request.isApproved, isFalse);
      expect(request.isRejected, isFalse);
      expect(request.formattedDuration, '4h');
      expect(request.statusLabel, 'Pendente');

      final approvedRequest = request.copyWith(status: AppConstants.statusApproved);
      expect(approvedRequest.isApproved, isTrue);
      expect(approvedRequest.statusLabel, 'Aprovada');
    });
  });

  group('StatusBadge Widget Tests', () {
    testWidgets('Renders correct label for pending and approved status', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StatusBadge(status: AppConstants.statusPending),
          ),
        ),
      );
      expect(find.text('Pendente'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StatusBadge(status: AppConstants.statusApproved),
          ),
        ),
      );
      expect(find.text('Aprovada'), findsOneWidget);
    });
  });

  group('DatePicker & Localization Tests', () {
    testWidgets('showDatePicker opens and renders successfully in pt_BR locale', (tester) async {
      DateTime? selectedDate;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('pt', 'BR'),
            Locale('pt'),
            Locale('en'),
          ],
          locale: const Locale('pt', 'BR'),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime(now.year, now.month, now.day),
                    firstDate: DateTime(now.year - 1, 1, 1),
                    lastDate: DateTime(now.year + 1, 12, 31),
                    locale: const Locale('pt', 'BR'),
                    helpText: 'Selecione a Data da Hora Extra',
                    cancelText: 'Cancelar',
                    confirmText: 'Confirmar',
                  );
                  selectedDate = picked;
                },
                child: const Text('Abrir Seletor de Data'),
              ),
            ),
          ),
        ),
      );

      // Tap button to open date picker
      await tester.tap(find.text('Abrir Seletor de Data'));
      await tester.pumpAndSettle();

      // Verify that DatePicker opened with Portuguese helpText and confirmText
      expect(find.text('Selecione a Data da Hora Extra'), findsOneWidget);
      expect(find.text('Confirmar'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);

      // Tap Confirmar to close and select
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();

      expect(selectedDate, isNotNull);
    });
  });
}
