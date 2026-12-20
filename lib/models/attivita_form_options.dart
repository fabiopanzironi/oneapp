class AnticipoOption {
  final int minuti;
  final String label;

  const AnticipoOption({required this.minuti, required this.label});
}

const List<String> periodicitaAttivita = [
    'Una tantum',
    'Mensile',
    'Bimestrale',
    'Trimestrale',
    'Quadrimestrale',
    'Annuale',
  ];

const List<AnticipoOption> anticipoOptions = [
    AnticipoOption(minuti: 15, label: '15 minuti prima'),
    AnticipoOption(minuti: 30, label: '30 minuti prima'),
    AnticipoOption(minuti: 60, label: '1 ora prima'),
    AnticipoOption(minuti: 180, label: '3 ore prima'),
    AnticipoOption(minuti: 1440, label: '1 giorno prima'),
    AnticipoOption(minuti: 2880, label: '2 giorni prima'),
    AnticipoOption(minuti: 10080, label: '1 settimana prima'),
  ];
