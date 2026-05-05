class AppCategories {
  static const Map<String, List<String>> tree = {
    'Vía': [
      'Excavación',
      'A2-4 (Subrasante)',
      'Sub-base',
      'Base',
      'Carpeta asfáltica',
      'Cuneta',
      'Bordillo',
      'Talud de corte',
      'Talud de relleno',
    ],
    'Alcantarilla': [
      'Excavación',
      'Regularización',
      'Hormigón de replantillo',
      'Hormigón estructural',
      'Relleno',
      'Cabezales',
    ],
    'Puente': [
      'Excavación',
      'Cimentación',
      'Columnas',
      'Vigas',
      'Losa',
      'Parapeto',
      'Relleno de accesos',
    ],
    'Drenaje': [
      'Cuneta revestida',
      'Canal de coronación',
      'Colector',
      'Sumidero',
    ],
    'Señalización': [
      'Horizontal',
      'Vertical',
      'Barreras de seguridad',
      'Delineadores',
    ],
    'Obras de contención': [
      'Muro de gavión',
      'Muro de hormigón',
      'Muro de tierra armada',
    ],
    'Movimiento de tierras': [
      'Desbosque',
      'Descapote',
      'Excavación a máquina',
      'Terraplén',
    ],
  };

  static List<String> get categories => tree.keys.toList();

  static List<String> getSubcategories(String category) =>
      tree[category] ?? [];
}

const List<String> kAccessLevels = [
  'Topógrafo',
  'Residente de obra',
  'Inspector',
  'Director de proyecto',
  'Administrador',
];

const List<String> kStatusList = [
  'pendiente',
  'en_progreso',
  'completado',
  'revisado',
];

const Map<String, String> kStatusLabels = {
  'pendiente': 'Pendiente',
  'en_progreso': 'En progreso',
  'completado': 'Completado',
  'revisado': 'Revisado',
};
