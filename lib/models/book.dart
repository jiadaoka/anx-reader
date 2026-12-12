import 'package:anx_reader/enums/chapter_split_method.dart';
import 'package:anx_reader/models/chapter_split_snapshot.dart';
import 'package:anx_reader/utils/get_path/get_base_path.dart';

class Book {
  int id;
  String title;
  String coverPath;
  String filePath;
  String lastReadPosition;
  double readingPercentage;
  String author;
  bool isDeleted;
  String? description;
  double rating;
  int groupId;
  String? md5;
  DateTime createTime;
  DateTime updateTime;

  /// 切割这本书时绑定的规则标识；兜底与旧书为空。
  String? splitRuleId;

  /// 切割这本书时的规则快照；兜底与旧书为空。
  ChapterSplitSnapshot? splitSnapshot;

  /// 目录的解析方式；非 TXT 书与旧书为空。
  ChapterSplitMethod? splitMethod;

  /// 导入时保留的 TXT 副本在应用内的相对路径。
  String? sourceTxtPath;

  /// 副本字节数；副本不可用时为空。
  int? sourceTxtSize;

  Book(
      {required this.id,
      required this.title,
      required this.coverPath,
      required this.filePath,
      required this.lastReadPosition,
      required this.readingPercentage,
      required this.author,
      required this.isDeleted,
      this.description,
      required this.rating,
      this.groupId = 0,
      this.md5,
      this.splitRuleId,
      this.splitSnapshot,
      this.splitMethod,
      this.sourceTxtPath,
      this.sourceTxtSize,
      required this.createTime,
      required this.updateTime});

  factory Book.mock() {
    return Book(
      id: 1,
      title: 'Mock Book',
      coverPath: '',
      filePath: '',
      lastReadPosition: '',
      readingPercentage: 0.78,
      author: 'Anx',
      isDeleted: false,
      rating: 0,
      createTime: DateTime.now(),
      updateTime: DateTime.now(),
    );
  }

  String get coverFullPath {
    return getBasePath(coverPath);
  }

  String get fileFullPath {
    return getBasePath(filePath);
  }

  Map<String, Object?> toMap() {
    return {
      'title': title,
      'cover_path': coverPath,
      'file_path': filePath,
      'last_read_position': lastReadPosition,
      'reading_percentage': readingPercentage,
      'author': author,
      'is_deleted': isDeleted ? 1 : 0,
      'description': description,
      'rating': rating,
      'group_id': groupId,
      'file_md5': md5,
      'split_rule_id': splitRuleId,
      'split_snapshot': splitSnapshot?.toJson(),
      'split_method': splitMethod?.storageValue,
      'source_txt_path': sourceTxtPath,
      'source_txt_size': sourceTxtSize,
      'create_time': createTime.toIso8601String(),
      'update_time': updateTime.toIso8601String(),
    };
  }

  Book copyWith({
    int? id,
    String? title,
    String? coverPath,
    String? filePath,
    String? lastReadPosition,
    double? readingPercentage,
    String? author,
    bool? isDeleted,
    String? description,
    double? rating,
    int? groupId,
    String? md5,
    String? splitRuleId,
    ChapterSplitSnapshot? splitSnapshot,
    ChapterSplitMethod? splitMethod,
    String? sourceTxtPath,
    int? sourceTxtSize,
    DateTime? createTime,
    DateTime? updateTime,
  }) {
    return Book(
      id: id ?? this.id,
      title: title ?? this.title,
      coverPath: coverPath ?? this.coverPath,
      filePath: filePath ?? this.filePath,
      lastReadPosition: lastReadPosition ?? this.lastReadPosition,
      readingPercentage: readingPercentage ?? this.readingPercentage,
      author: author ?? this.author,
      isDeleted: isDeleted ?? this.isDeleted,
      description: description ?? this.description,
      rating: rating ?? this.rating,
      groupId: groupId ?? this.groupId,
      md5: md5 ?? this.md5,
      splitRuleId: splitRuleId ?? this.splitRuleId,
      splitSnapshot: splitSnapshot ?? this.splitSnapshot,
      splitMethod: splitMethod ?? this.splitMethod,
      sourceTxtPath: sourceTxtPath ?? this.sourceTxtPath,
      sourceTxtSize: sourceTxtSize ?? this.sourceTxtSize,
      createTime: createTime ?? this.createTime,
      updateTime: updateTime ?? this.updateTime,
    );
  }

  factory Book.fromDb(Map<String, dynamic> map) {
    return Book(
      id: map['id'] as int,
      title: map['title'] as String? ?? '',
      coverPath: map['cover_path'] as String? ?? '',
      filePath: map['file_path'] as String? ?? '',
      lastReadPosition: map['last_read_position'] as String? ?? '',
      readingPercentage: (map['reading_percentage'] as num?)?.toDouble() ?? 0.0,
      author: map['author'] as String? ?? '',
      isDeleted: (map['is_deleted'] as int? ?? 0) == 1,
      description: map['description'] as String?,
      rating: (map['rating'] as num?)?.toDouble() ?? 0.0,
      groupId: map['group_id'] as int? ?? 0,
      md5: map['file_md5'] as String?,
      splitRuleId: map['split_rule_id'] as String?,
      splitSnapshot: ChapterSplitSnapshot.tryParse(
        map['split_snapshot'] as String?,
      ),
      splitMethod: ChapterSplitMethod.fromStorage(
        map['split_method'] as String?,
      ),
      sourceTxtPath: map['source_txt_path'] as String?,
      sourceTxtSize: (map['source_txt_size'] as num?)?.toInt(),
      createTime: DateTime.parse(map['create_time'] as String),
      updateTime: DateTime.parse(map['update_time'] as String),
    );
  }
}
