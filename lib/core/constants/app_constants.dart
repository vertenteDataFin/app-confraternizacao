class AppConstants {
  static const String appName = 'Confraternização 2026';
  static const String appTagline = 'Confirmação de Presença Oficial';

  // Informações do Evento
  static const String eventTitle = 'Festa de Fim de Ano 2026';
  static const String eventSubtitle = 'Celebrando Nossas Conquistas Juntos';
  static const String eventDateText = 'Sábado, 19 de Dezembro de 2026 • 12:00';
  static const String eventLocation = 'Clube da Associação / Sede Campestre';

  // Pontos de Transporte / Ônibus da Empresa
  static const List<String> transportPoints = [
    'Fazenda Pedra',
    'Fazenda Vertente',
    'Fazenda Nova Esperança',
    'Fazenda São Domingos',
    'Fazenda Marques',
    'Fazenda Utu Guaçu',
    'Fazenda Espora de Ouro',
    'Sede / Cidade (Praça Central)',
    'Transporte Próprio (Carro/Moto)',
  ];

  // Opções de Restrição Alimentar
  static const List<String> dietaryOptions = [
    'Nenhuma',
    'Vegetariano',
    'Vegano',
    'Sem Glúten (Celíaco)',
    'Sem Lactose',
    'Outra',
  ];

  // Setores Oficiais (gerenciaFolhaPgt)
  static const List<String> departments = [
    'Pecuária & Manejo',
    'Agrícola & Irrigação',
    'Máquinas & Operação',
    'Manutenção & Oficina',
    'Armazém & Almoxarifado',
    'Apoio & Serviços Gerais',
    'Administrativo & Gestão',
  ];

  // Fazendas / Unidades
  static const List<String> farms = [
    'Fazenda Pedra',
    'Fazenda Vertente',
    'Fazenda Nova Esperança',
    'Fazenda São Domingos',
    'Fazenda Marques',
    'Fazenda Utu Guaçu',
    'Fazenda Espora de Ouro',
  ];

  // Tipos de Hora Extra
  static const String type50 = '50% (Dia Útil)';
  static const String type100 = '100% (Domingos/Feriados)';
  static const String typeNight = 'Noturna (Adicional)';
  static const String typeBank = 'Banco de Horas';

  static const List<String> overtimeTypes = [
    type50,
    type100,
    typeNight,
    typeBank,
  ];

  // Motivos padrão
  static const List<String> defaultReasons = [
    'Demanda urgente de produção / Entrega de pedidos',
    'Manutenção preventiva / corretiva emergencial',
    'Fechamento mensal / Balanço / Faturamento',
    'Cobertura de falta / Atestado de colaborador',
    'Carga, descarga e expedição extraordinária',
    'Atendimento a cliente / Suporte crítico',
    'Auditoria / Inventário de estoque',
    'Treinamento ou implantação de novos sistemas',
    'Outro (Descrever nas observações)',
  ];

  // Status da Solicitação
  static const String statusPending = 'pending';
  static const String statusApproved = 'approved';
  static const String statusRejected = 'rejected';
  static const String statusCancelled = 'cancelled';

  // Perfis de Usuário
  static const String roleEmployee = 'employee'; // Qualquer colaborador
  static const String roleManager = 'manager';   // Gestor / Aprovador
  static const String roleAdmin = 'admin';       // RH / Administrador
}
