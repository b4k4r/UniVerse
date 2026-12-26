/// Closed list of universities. Mirrors the `universities` seed in
/// supabase/migrations/20261226000001_init.sql — keep both in sync
/// (test/data/universities_test.dart checks this).
library;

class University {
  const University(this.id, this.name, this.shortName);
  final String id;
  final String name;
  final String shortName;
}

const universities = <University>[
  University('ucp', 'University of Central Punjab', 'UCP'),
  University('ucp-bs', 'University of Central Punjab — BS Campus', 'UCP BS Campus'),
  University('pu', 'University of the Punjab', 'PU'),
  University('uet', 'University of Engineering and Technology, Lahore', 'UET'),
  University('lums', 'Lahore University of Management Sciences', 'LUMS'),
  University('gcu', 'Government College University, Lahore', 'GCU'),
  University('fast', 'FAST-NUCES, Lahore Campus', 'FAST'),
  University('comsats', 'COMSATS University Islamabad, Lahore Campus', 'COMSATS'),
  University('umt', 'University of Management and Technology', 'UMT'),
  University('itu', 'Information Technology University', 'ITU'),
  University('uol', 'The University of Lahore', 'UOL'),
  University('superior', 'Superior University', 'Superior'),
  University('fccu', 'Forman Christian College (A Chartered University)', 'FCCU'),
  University('lse', 'Lahore School of Economics', 'LSE'),
  University('bnu', 'Beaconhouse National University', 'BNU'),
  University('lcwu', 'Lahore College for Women University', 'LCWU'),
  University('kinnaird', 'Kinnaird College for Women University', 'Kinnaird'),
  University('ue', 'University of Education, Lahore', 'UE'),
  University('uvas', 'University of Veterinary and Animal Sciences', 'UVAS'),
  University('kemu', 'King Edward Medical University', 'KEMU'),
  University('uhs', 'University of Health Sciences', 'UHS'),
  University('fjmu', 'Fatima Jinnah Medical University', 'FJMU'),
  University('uchs', 'University of Child Health Sciences', 'UCHS'),
  University('nca', 'National College of Arts', 'NCA'),
  University('vu', 'Virtual University of Pakistan', 'VU'),
  University('lgu', 'Lahore Garrison University', 'LGU'),
  University('minhaj', 'Minhaj University Lahore', 'MUL'),
  University('usa', 'University of South Asia', 'USA'),
  University('hajvery', 'Hajvery University', 'HU'),
  University('leads', 'Lahore Leads University', 'Leads'),
  University('uhe', 'University of Home Economics, Lahore', 'UHE'),
  University('ptut', 'Punjab Tianjin University of Technology', 'PTUT'),
  University('bahria', 'Bahria University, Lahore Campus', 'Bahria'),
  University('riphah', 'Riphah International University, Lahore Campus', 'Riphah'),
  University('numl', 'National University of Modern Languages, Lahore Campus', 'NUML'),
  University('qarshi', 'Qarshi University', 'Qarshi'),
  University('giu', 'Green International University', 'GIU'),
];

University? universityById(String? id) {
  for (final u in universities) {
    if (u.id == id) return u;
  }
  return null;
}
