// BGCSE examination centres (Botswana Examinations Council). Generated
// from the centre list supplied for Mind Arena; the same rows are seeded into
// the `centres` table by supabase/schema.sql. Keep the two in step.

/// Country used for every BGCSE profile.
const bgcseNation = 'Botswana';

class ExamCentre {
  const ExamCentre(this.code, this.name, this.town, this.region, this.type);

  /// BEC centre number, e.g. BW801.
  final String code;
  final String name;
  final String town;

  /// Region used for the region leaderboard.
  final String region;

  /// 'Government' or 'Private'.
  final String type;
}

const becCentres = <ExamCentre>[
  ExamCentre('BW800', 'Moeng College', 'Moeng', 'Central', 'Government'),
  ExamCentre('BW801', 'Swaneng Hill School', 'Serowe', 'Central', 'Government'),
  ExamCentre(
    'BW802',
    'Gaborone Secondary School',
    'Gaborone',
    'South East',
    'Government',
  ),
  ExamCentre(
    'BW803',
    'St Joseph\'s College',
    'Gaborone',
    'South East',
    'Government',
  ),
  ExamCentre('BW804', 'Moeding College', 'Otse', 'South East', 'Government'),
  ExamCentre(
    'BW805',
    'Mater Spei College',
    'Francistown',
    'North East',
    'Government',
  ),
  ExamCentre('BW806', 'Shashe River School', 'Shashe', 'Central', 'Government'),
  ExamCentre(
    'BW807',
    'Molefi Senior Secondary School',
    'Mochudi',
    'Kgatleng',
    'Government',
  ),
  ExamCentre(
    'BW810',
    'Kgari Sechele Senior Secondary School',
    'Molepolole',
    'Kweneng',
    'Government',
  ),
  ExamCentre(
    'BW811',
    'Lobatse Secondary School',
    'Lobatse',
    'South East',
    'Government',
  ),
  ExamCentre(
    'BW812',
    'Tutume Mcconnell Community College',
    'Tutume',
    'Central',
    'Government',
  ),
  ExamCentre(
    'BW813',
    'Madiba Senior Secondary School',
    'Mahalapye',
    'Central',
    'Government',
  ),
  ExamCentre(
    'BW814',
    'Maun Senior Secondary School',
    'Maun',
    'North West',
    'Government',
  ),
  ExamCentre(
    'BW815',
    'Selibe Phikwe Senior Secondary School',
    'Selibe Phikwe',
    'Central',
    'Government',
  ),
  ExamCentre(
    'BW816',
    'Lotsane Senior Secondary School',
    'Palapye',
    'Central',
    'Government',
  ),
  ExamCentre(
    'BW817',
    'Ledumang Senior Secondary School',
    'Gaborone',
    'South East',
    'Government',
  ),
  ExamCentre(
    'BW818',
    'Francistown Senior Secondary School',
    'Francistown',
    'North East',
    'Government',
  ),
  ExamCentre(
    'BW819',
    'Kagiso Senior Secondary School',
    'Ramotswa',
    'South East',
    'Government',
  ),
  ExamCentre(
    'BW820',
    'Letlhakane Senior Secondary School',
    'Letlhakane',
    'Central',
    'Government',
  ),
  ExamCentre(
    'BW821',
    'Moshupa Secondary School',
    'Moshupa',
    'Southern',
    'Government',
  ),
  ExamCentre(
    'BW822',
    'Naledi Senior Secondary School',
    'Gaborone',
    'South East',
    'Government',
  ),
  ExamCentre(
    'BW823',
    'Matsha Community College',
    'Kang',
    'Kgalagadi',
    'Government',
  ),
  ExamCentre(
    'BW824',
    'Matshekge Hill Senior Secondary School',
    'Bobonong',
    'Central',
    'Government',
  ),
  ExamCentre(
    'BW825',
    'Shoshong Senior Secondary School',
    'Shoshong',
    'Central',
    'Government',
  ),
  ExamCentre(
    'BW826',
    'Masunga Senior Secondary School',
    'Masunga',
    'North East',
    'Government',
  ),
  ExamCentre(
    'BW827',
    'Ghanzi Senior Secondary School',
    'Ghanzi',
    'Ghanzi',
    'Government',
  ),
  ExamCentre(
    'BW836',
    'Gabane Private Secondary School',
    'Gabane',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW860',
    'Gaborone Private Centre',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW862',
    'Tsholofelo Private Centre',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW863',
    'Palapye Private Centre',
    'Palapye',
    'Central',
    'Private',
  ),
  ExamCentre('BW864', 'Serowe Private Centre', 'Serowe', 'Central', 'Private'),
  ExamCentre(
    'BW865',
    'Selebi Private Centre',
    'Selibe Phikwe',
    'Central',
    'Private',
  ),
  ExamCentre(
    'BW866',
    'Tlokweng Private Centre',
    'Tlokweng',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW868',
    'Lekhubu Private Centre',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW874',
    'Orapa Adult Education Centre',
    'Orapa',
    'Central',
    'Private',
  ),
  ExamCentre(
    'BW875',
    'Boteti Unified Secondary School',
    'Letlhakane',
    'Central',
    'Government',
  ),
  ExamCentre(
    'BW876',
    'Phaphamang Secondary School',
    'Lobatse',
    'South East',
    'Private',
  ),
  ExamCentre('BW877', 'Kanye Private School', 'Kanye', 'Southern', 'Private'),
  ExamCentre(
    'BW881',
    'Mpepu Private Secondary School',
    'Molepolole',
    'Kweneng',
    'Private',
  ),
  ExamCentre(
    'BW882',
    'Francistown Private School',
    'Francistown',
    'North East',
    'Private',
  ),
  ExamCentre(
    'BW883',
    'Lesedi Private Centre',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW884',
    'Premier Unified Secondary School',
    'Maun',
    'North West',
    'Private',
  ),
  ExamCentre(
    'BW885',
    'Distance Education College',
    'Selibe Phikwe',
    'Central',
    'Private',
  ),
  ExamCentre(
    'BW887',
    'Young Women\'s Christian Association',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW889',
    'Mahalapye Private Centre',
    'Mahalapye',
    'Central',
    'Private',
  ),
  ExamCentre(
    'BW892',
    'Naledi Private Centre',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW895',
    'Woodhall Private Centre',
    'Lobatse',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW896',
    'K R D A Private Centre',
    'Molepolole',
    'Kweneng',
    'Private',
  ),
  ExamCentre(
    'BW897',
    'Capital Continuation Classes',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW898',
    'Babusi Private Centre',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW900',
    'Kasane Private Centre',
    'Kasane',
    'North West',
    'Private',
  ),
  ExamCentre(
    'BW903',
    'Bosele Secondary School',
    'Gaborone',
    'South East',
    'Government',
  ),
  ExamCentre(
    'BW906',
    'Ghanzi Brigade Development Trust',
    'Ghanzi',
    'Ghanzi',
    'Private',
  ),
  ExamCentre(
    'BW908',
    'Kagisano Private Secondary School',
    'Maun',
    'North West',
    'Private',
  ),
  ExamCentre(
    'BW909',
    'Terrence Private Secondary School',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW910',
    'Mahalapye Unified Secondary School',
    'Mahalapye',
    'Central',
    'Government',
  ),
  ExamCentre('BW913', 'Bocodol Kang', 'Kang', 'Kgalagadi', 'Private'),
  ExamCentre(
    'BW914',
    'Forest Hill English Medium Unified',
    'Kanye',
    'Southern',
    'Private',
  ),
  ExamCentre('BW915', 'Maun Private Center', 'Maun', 'North West', 'Private'),
  ExamCentre('BW916', 'Bocodol Letlhakane', 'Letlhakane', 'Central', 'Private'),
  ExamCentre(
    'BW917',
    'Bocodol Francistown',
    'Francistown',
    'North East',
    'Private',
  ),
  ExamCentre(
    'BW918',
    'Gaborone International School and College',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW919',
    'Tabitha Private Secondary School',
    'Francistown',
    'North East',
    'Private',
  ),
  ExamCentre(
    'BW920',
    'Kanye Brigade Development Trust',
    'Kanye',
    'Southern',
    'Private',
  ),
  ExamCentre(
    'BW921',
    'Mega-Size Private Secondary School',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW922',
    'Green Meadows Secondary School',
    'Serowe',
    'Central',
    'Private',
  ),
  ExamCentre(
    'BW925',
    'St Bernadette\'s Secondary School',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre(
    'BW926',
    'Royal Secondary School',
    'Palapye',
    'Central',
    'Private',
  ),
  ExamCentre(
    'BW927',
    'Gaborone West Private Centre',
    'Gaborone',
    'South East',
    'Private',
  ),
  ExamCentre('BW933', 'Gantsi BOU', 'Ghanzi', 'Ghanzi', 'Private'),
  ExamCentre('BW934', 'Tsabong BOU', 'Tsabong', 'Kgalagadi', 'Private'),
  ExamCentre(
    'BW935',
    'Mahalapye East Private Centre',
    'Mahalapye',
    'Central',
    'Private',
  ),
  ExamCentre(
    'BW936',
    'Bobonong Private Centre',
    'Bobonong',
    'Central',
    'Private',
  ),
  ExamCentre(
    'BW937',
    'Serorome Private Centre',
    'Palapye',
    'Central',
    'Private',
  ),
  ExamCentre(
    'BW950',
    'Good Hope Senior Secondary School',
    'Goodhope',
    'Southern',
    'Government',
  ),
  ExamCentre(
    'BW951',
    'Mogoditshane Senior Secondary School',
    'Mogoditshane',
    'Kweneng',
    'Government',
  ),
  ExamCentre(
    'BW953',
    'Nata Senior Secondary School',
    'Nata',
    'Central',
    'Government',
  ),
  ExamCentre(
    'BW954',
    'Shakawe Senior Secondary School',
    'Shakawe',
    'North West',
    'Government',
  ),
  ExamCentre(
    'BW955',
    'Tsabong Unified Secondary',
    'Tsabong',
    'Kgalagadi',
    'Government',
  ),
  ExamCentre(
    'BW956',
    'Mahupu Unified Senior School',
    'Letlhakeng',
    'Kweneng',
    'Government',
  ),
];

/// The centre a saved profile refers to, matched on the official name (and
/// region, when given). Null for schools typed in before centres existed.
ExamCentre? centreForSchool(String school, [String? region]) {
  final s = school.trim().toLowerCase();
  final r = region?.trim().toLowerCase();
  for (final c in becCentres) {
    if (c.name.toLowerCase() == s &&
        (r == null || c.region.toLowerCase() == r)) {
      return c;
    }
  }
  return null;
}

/// Centres whose name, town, region or code contain [query].
List<ExamCentre> searchCentres(String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return becCentres;
  return [
    for (final c in becCentres)
      if ('${c.name} ${c.town} ${c.region} ${c.code}'.toLowerCase().contains(q))
        c,
  ];
}

/// Regions used by the BEC centres, for students who are not at a centre.
/// Kept identical to the centre regions so region boards line up.
const bgcseRegions = [
  'Central',
  'Ghanzi',
  'Kgalagadi',
  'Kgatleng',
  'Kweneng',
  'North East',
  'North West',
  'South East',
  'Southern',
];
