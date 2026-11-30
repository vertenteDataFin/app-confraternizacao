# HoraExtra Fácil (appAutHoraExtra)

> **Status do Projeto:** ⚠️ **Em Desenvolvimento Ativo (Versão Beta / Piloto)**  
> Este aplicativo encontra-se em constante evolução, passando por testes de validação, ajustes de interface e aprimoramento contínuo de regras de negócio.

---

## 📌 Sobre o Projeto

O **HoraExtra Fácil** é uma plataforma corporativa desenvolvida em **Flutter** para modernizar, agilizar e auditar todo o ciclo de vida de **solicitação, autorização, conferência e fechamento de horas extras**.

Projetado especialmente para operações agropecuárias, industriais e corporativas (como fazendas, armazéns, oficinas e áreas administrativas), o aplicativo resolve os principais gargalos de processos manuais:
- Elimina formulários de papel e planilhas descentralizadas.
- Evita horas extras não autorizadas ou em desacordo com as escalas.
- Aplica automaticamente as regras trabalhistas e convenções vigentes.
- Fornece auditoria cruzada com relógios de ponto eletrônico.
- Disponibiliza dados consolidados e confiáveis para o RH e fechamento da folha de pagamento.

---

## 🎯 Para que o Aplicativo Serve?

O sistema conecta colaboradores, gestores de setor e o departamento de Recursos Humanos em uma única plataforma integrada:

### 1. Para o Colaborador
- **Registro Rápido e Descomplicado**: Envio de solicitações de horas extras com data, horários de início e fim, justificativa operacional e setor.
- **Cálculo Automático**: Classificação automática do tipo de hora extra (50% em dias úteis, 100% em domingos e feriados, adicional noturno) sem exigir cálculo manual pelo trabalhador.
- **Acompanhamento em Tempo Real**: Notificação visual do status de cada pedido (*Pendente*, *Aprovado*, *Recusado*).

### 2. Para os Gestores de Setor
- **Central de HE (Aprovações)**: Visão clara e restrita exclusivamente aos colaboradores do seu próprio setor/alçada.
- **Controle Operacional**: Autorização ou recusa fundamentada de pedidos pendentes, com suporte a aprovação individual ou em lote.
- **Painel de Horas do Setor**: Métricas e ranking das horas realizadas na sua equipe.

### 3. Para o RH e Administradores
- **Visão Corporativa Geral**: Acesso irrestrito a todas as unidades, fazendas e setores.
- **Auditoria e Cruzamento com Relógio de Ponto (.TXT)**: Importação de arquivos de marcação de ponto (REP) para confrontar os registros do relógio físico com as horas extras lançadas, destacando divergências.
- **Dashboard Gerencial & Exportação**: Filtros dinâmicos recolhíveis por setor, métricas de custos/horas, ranking de colaboradores e exportação de relatórios prontos para o fechamento de folha.
- **Gestão de Usuários**: Moderação e aprovação de novos cadastros, ajuste de perfis/setores e exclusão segura de contas.

---

## 🚀 Principais Funcionalidades

- **Cálculo e Enquadramento Inteligente**: Identificação automática de feriados nacionais, finais de semana e períodos noturnos.
- **Filtro Recolhível por Setor**: Navegação moderna com expansão e contadores em tempo real tanto no Dashboard quanto na Central de HE.
- **Cruzamento com Relógio de Ponto**: Upload e processamento de arquivos de ponto eletrônico com identificação de inconsistências.
- **Design 100% Responsivo**: Interface adaptável para celulares, tablets e computadores desktop.
- **Sincronização em Tempo Real**: Armazenamento em nuvem com segurança de regras de acesso e atualização instantânea de dados.

---

## 🛠️ Tecnologias Utilizadas

- **Frontend / Mobile / Web**: [Flutter](https://flutter.dev/) (Dart) com arquitetura em camadas e componentes Material 3.
- **Backend as a Service**: [Google Firebase](https://firebase.google.com/):
  - **Firebase Authentication**: Autenticação segura de usuários.
  - **Cloud Firestore**: Banco de dados NoSQL reativo em tempo real.
  - **Firebase Hosting**: Publicação contínua da versão Web em produção.

---

## 🌐 Acesso em Produção

A versão Web do aplicativo para testes e homologação está hospedada em:  
🔗 **[https://app-hora-extra-2026.web.app](https://app-hora-extra-2026.web.app)**

---

## 📋 Como Executar Localmente

### Pré-requisitos
- Flutter SDK instalado (versão 3.x ou superior).
- Google Chrome (para executar na Web) ou emulador Android/iOS.
- CLI do Firebase configurada (para deploy e regras de segurança).

### Passos
```bash
# 1. Clone ou acerte a pasta do repositório
cd appAutHoraExtra

# 2. Obtenha os pacotes e dependências
flutter pub get

# 3. Execute em modo de desenvolvimento (ex: Chrome Web)
flutter run -d chrome

# 4. Gerar build de produção para a Web
flutter build web --release
```

---

## 📄 Licença e Uso

Este projeto é de uso interno e corporativo, voltado para gestão de pessoal e fechamento de folha. Todos os direitos reservados.
