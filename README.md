# App Confraternização 2026 🎉

> **Confirmação de Presença Oficial (RSVP) da Festa de Final de Ano**  
> Aplicativo corporativo desenvolvido em **Flutter** para confirmação ágil de presença dos colaboradores e organização de logística de transporte, acompanhantes e alimentação para o evento.

---

## 📌 Funcionalidades Principais

### 🚀 Modo Rápido para o Colaborador
- **Busca Direta por Matrícula ou Nome**: Puxa automaticamente da folha de pagamento oficial (`active_employees.json`) os dados de **Nome Completo**, **Matrícula**, **Cargo**, **Setor** e **Unidade/Fazenda**.
- **Resposta Instantânea**: Confirmação visual (*Sim, estarei presente!* ou *Infelizmente não poderei comparecer*).
- **Acompanhante**: Opção para indicar acompanhante (cônjuge/parceiro).
- **Filhos / Crianças**: Quantidade de dependentes de até 12 anos.
- **Logística de Ônibus**: Escolha do ponto de embarque da empresa (ex: Fazenda Pedra, Fazenda Vertente, Sede/Cidade, etc.).
- **Alimentação**: Indicação de restrições alimentares (Vegetariano, Vegano, Sem Glúten, Sem Lactose).
- **Comprovante / Voucher Digital**: Emissão de convite digital com código de confirmação na hora.

---

### 📊 Painel da Organização / RH (Acesso com Senha)
- Acesso restrito com senha administrativa (`2026` / `rh2026`).
- **Métricas em Tempo Real**:
  - Total de colaboradores confirmados
  - Total de acompanhantes e crianças
  - **Headcount Geral** (estimativa total de pessoas para o buffet)
  - Recusas justificadas
  - Total de passageiros de ônibus
- **Lista de Presença & Check-in na Portaria**: Marcação da entrada dos convidados no dia do evento.
- **Relatório para WhatsApp / E-mail**: Botão de 1 clique para copiar o resumo consolidado pronto para envio.

---

## 🛠️ Tecnologias
- **Flutter Web / Mobile** (Dart)
- **Google Firebase**:
  - Cloud Firestore (`event_rsvps` com persistência offline)
  - Firebase Hosting
- **GitHub Pages**: Deploy contínuo via GitHub Actions.

---

## 🌐 Acesso Online

- **GitHub Pages**: [https://vertentedatafin.github.io/app-confraternizacao/](https://vertentedatafin.github.io/app-confraternizacao/)
