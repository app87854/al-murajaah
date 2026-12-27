import '../../core/audio/sample_catalog.dart';
import '../../core/audio/session_spec.dart';
import '../../core/audio/recording_source.dart';

const developerWebsite = 'https://s-adnan.dev';
const developerName = 'S. Adnan';
const developerGithub = 'https://github.com/S-Adnan-11';
const storyApproved = true;
const originStory = r''' بسم الله الرحمن الرحيم

كان ناس يحدثني عن كيفية مواصلته الحفظ والمراجعة والقراءة عمومًا أثناء تدريبه في برنامج SIWES، أي تدريب الهندسة المدنية.

فبين الدراسة والعمل في الموقع واجتماعات الهندسة الإنشائية والتنقل ذهابًا وإيابًا وغير ذلك، كان لا يزال يجد وقتًا للقراءة. وهذا الإصرار مما يعجبني فيه.

وكانت طريقته التي وجدها أن يسجّل شاشة هاتفه أثناء تشغيل مقطع يريد مراجعته أو حفظه، ثم يحوّل مقاطع الفيديو إلى صوت ويستمع إلى تلك التسجيلات مكررة، قبل أن يجلس للحفظ كما ينبغي.

ثم قال لي ذات يوم إنه لم يراجع أو يحفظ (فيما أظن) لأنه لم يسجّل الشاشة بعد. ففكرت في الأمر: يعني كان عليه أن يسجّل الشاشة ويحوّل التسجيل إلى صوت، ثم يحذف الفيديو بعد ذلك.
وشعرت أن ذلك يهدر وقتًا ومساحة كبيرين..

وكانت لديّ من قبل فكرة تطبيق كهذا، فبعد تلك المحادثة قررت أن أركّز وأبنيه أخيرًا بإذن الله، أي: وسيلة لاختيار مقطع والاستماع إليه مكررًا وحفظه والعودة إليه دون تسجيل أي شيء من جديد، وبالطبع فإن غوني بوكار زارامي هو القارئ المفضّل هنا. جزاه الله ﷻ خيرًا وفيرًا.

غير أنني استعنت بالشيخ عمر إدريس والشيخ يحيى إبراهيم محمد في السور التي كان فيها صوت الشيخ محمد زارامي معيبًا. جزاهم الله ﷻ جميعًا خيرًا.

وكنت قد وجدت آنذاك تطبيقي Al-Muḥaffiz وEl-Moḥaffez، لكنهما كانا محدودين ولم أستطع ضبط القارئ المفضّل فيهما،
كما أن بعض إعدادات المرتل والمجوّد لم تناسب ما كنت أقصده.

فبنينا هذا...

فَسَمَّيْنَاهُ الْمُرَاجَعَة

...فصار «المراجعة».

ولله الحمد.

لم يكن ناس يعلم حتى أنني بدأت العمل عليه بعد حديثنا. أما الإصدار النهائي فسيكون..

وكان شيخه عبد الرحمن، حفظه الله ﷻ، قد نصحهم ذات مرة بمنهجية نميل إليها. قال:

[وسيلة التعلّم التكرار، ووسيلة الحفظ التكرار، ووسيلة تثبيت ما حفظته التكرار.]

وتلخّص تلك النصيحة كثيرًا مما صُنع هذا التطبيق للمساعدة فيه. وبما أنك وجدت هذا الركن الصغير، فقد أضفت لك بعض تلاوات ناصر وعبد الرحمن.

بدأت هذا لأيسّر الأمر قليلًا على أخي الصغير. ونرجو أيضًا أن ينفع الأمة، ونرجو الأجر من الله ﷻ 🤲.

والله ﷻ هو المستعان.

ولله الحمد والصلاة والسلام على رسول الله



✍️
S. Adnan
13.04.1448
24.09.2026
''';

/// Only owner-supplied, inspected, versioned recordings belong here.
const storyRecordings = <StoryRecording>[
  StoryRecording(
    SampleAsset(
      'brother-001',
      'الحج · التلاوة الختامية',
      'https://res.cloudinary.com/yw5eprsc/video/upload/v1791645967/E1-Nas-Hajj-end.mp3',
      3879749,
      '2c4ac4ebeb052d7feb67e776ffa457fc74ef8ab045331af301b7c8429da07cb3',
      reciter: 'ناصر',
      riwayah: null,
    ),
    96920,
  ),
  StoryRecording(
    SampleAsset(
      'brother-002',
      'إبراهيم · مقطع',
      'https://res.cloudinary.com/yw5eprsc/video/upload/v1791645951/E2-Nas-Ibrahim-part.mp3',
      832826,
      'e038674efe8b729239d3c8ef1e217d34ded0c91c2a60461e8bcaa7ac17b74804',
      reciter: 'ناصر',
      riwayah: null,
    ),
    20754,
  ),
  StoryRecording(
    SampleAsset(
      'brother-003',
      'النور · مقطع',
      'https://res.cloudinary.com/yw5eprsc/video/upload/v1791645961/E3-Nas-Nuur-part.mp3',
      1766965,
      '13c887e287718a4a8e9cdefc1b4f4f19f4603d6494c1aa3bd235f58b681ac591',
      reciter: 'ناصر',
      riwayah: null,
    ),
    44114,
  ),
  StoryRecording(
    SampleAsset(
      'origin-004',
      'الحج · التلاوة الختامية',
      'https://res.cloudinary.com/yw5eprsc/video/upload/v1791645964/E4-Sh-Abdulrahman-Hajj-end.mp3',
      3277991,
      '3ffe517d6b7555c6301b5c96603547eb8a5366a7daaceefe3a9c6c2cdaf7b9ec',
      reciter: 'الشيخ عبد الرحمن',
      riwayah: null,
    ),
    81874,
  ),
];

class StoryRecording extends RecordingSource {
  const StoryRecording(this.asset, this.durationMs);
  final SampleAsset asset;
  @override
  final int durationMs;
  @override
  String get assetId => asset.id;
  @override
  String get name => asset.name;
  String get creditName => '$name · ${asset.reciter}';
  @override
  int get byteSize => asset.bytes;
  @override
  SampleAsset get audioAsset => asset;
  @override
  bool get available => valid;
  @override
  String? get unavailableReason => valid ? null : 'التلاوة غير متاحة';
  bool get valid =>
      RegExp(r'^(brother|origin)-\d{3}$').hasMatch(asset.id) &&
      Uri.tryParse(asset.url)?.scheme == 'https' &&
      asset.reciter.trim().isNotEmpty &&
      asset.bytes > 0 &&
      durationMs >= 1000 &&
      RegExp(r'^[a-f0-9]{64}$').hasMatch(asset.sha256);
  SessionSpec get session =>
      SessionSpec(assetId: asset.id, durationMs: durationMs);
}
