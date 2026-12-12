import 'package:anx_reader/models/chapter_split_rule.dart';

/// 首次安装（以及升级后首次启动）播种的 29 条预置规则。
///
/// 内容与 `规则集-legado.json` 的 `patternDart` / `multiLine` / `caseSensitive`
/// 以及 `规则集-anx.json` 一致；播种之后与用户规则同权，升级不再覆盖。
const List<ChapterSplitRule> chapterSplitSeedRules = [
  ChapterSplitRule(
    id: 'legado_-1',
    name: '目录(去空白)',
    pattern:
        r'(?<=[　\s])(?:序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和]))).{0,30}$',
    enabled: true,
    order: 0,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-2',
    name: '目录',
    pattern:
        r'^[ 　\t]{0,4}(?:序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|篇(?!张))).{0,30}$',
    enabled: true,
    order: 1,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-3',
    name: '目录(匹配简介)',
    pattern:
        r'(?<=[　\s])(?:(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|回(?![合来事去])|场(?![和合比电是])|篇(?!张))).{0,30}$',
    enabled: false,
    order: 2,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-4',
    name: '目录(古典、轻小说备用)',
    pattern:
        r'^[ 　\t]{0,4}(?:序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|回(?![合来事去])|场(?![和合比电是])|话|篇(?!张))).{0,30}$',
    enabled: false,
    order: 3,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-5',
    name: '数字(纯数字标题)',
    pattern: r'(?<=[　\s])\d+\.?[ 　\t]{0,4}$',
    enabled: false,
    order: 4,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-6',
    name: '大写数字(纯数字标题)',
    pattern:
        r'(?<=[　\s])[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,12}[ 　\t]{0,4}$',
    enabled: false,
    order: 5,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-7',
    name: '数字混合(纯数字标题)',
    pattern:
        r'(?<=[　\s])[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟\d]{1,12}[ 　\t]{0,4}$',
    enabled: false,
    order: 6,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-8',
    name: '数字 分隔符 标题名称',
    pattern: r'^[ 　\t]{0,4}\d{1,5}[:：,.， 、_—\-].{1,30}$',
    enabled: true,
    order: 7,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-9',
    name: '大写数字 分隔符 标题名称',
    pattern:
        r'^[ 　\t]{0,4}(?:序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章?)[ 、_—\-].{1,30}$',
    enabled: true,
    order: 8,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-10',
    name: '数字混合 分隔符 标题名称',
    pattern:
        r'^[ 　\t]{0,4}(?:序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章?[ 、_—\-]|\d{1,5}章?[:：,.， 、_—\-]).{0,30}$',
    enabled: false,
    order: 9,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-11',
    name: '正文 标题/序号',
    pattern: r'^[ 　\t]{0,4}正文[ 　]{1,4}.{0,20}$',
    enabled: true,
    order: 10,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-12',
    name: 'Chapter/Section/Part/Episode 序号 标题',
    pattern:
        r'^[ 　\t]{0,4}(?:[Cc]hapter|[Ss]ection|[Pp]art|ＰＡＲＴ|[Nn][oO][.、]|[Ee]pisode|(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?!完|结)|终章|后记|尾声|番外)\s{0,4}\d{1,4}.{0,30}$',
    enabled: true,
    order: 11,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-13',
    name: 'Chapter(去简介)',
    pattern:
        r'^[ 　\t]{0,4}(?:[Cc]hapter|[Ss]ection|[Pp]art|ＰＡＲＴ|[Nn][Oo]\.|[Ee]pisode)\s{0,4}\d{1,4}.{0,30}$',
    enabled: false,
    order: 12,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-14',
    name: '特殊符号 序号 标题',
    pattern:
        r'(?<=[\s　])[【〔〖「『〈［\[](?:第|[Cc]hapter)[\d零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,10}[章节].{0,20}$',
    enabled: true,
    order: 13,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-15',
    name: '特殊符号 标题(成对)',
    pattern:
        r'(?<=[\s　]{0,4})(?:[\[〈「『〖〔《（【\(].{1,30}[\)】）》〕〗』」〉\]]?|(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?!完|结)|终章|后记|尾声|番外)[ 　]{0,4}$',
    enabled: false,
    order: 14,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-16',
    name: '特殊符号 标题(单个)',
    pattern:
        r'(?<=[\s　]{0,4})(?:[☆★✦✧].{1,30}|(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?!完|结)|终章|后记|尾声|番外)[ 　]{0,4}$',
    enabled: true,
    order: 15,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-17',
    name: '章/卷 序号 标题',
    pattern:
        r'^[ \t　]{0,4}(?:(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|[卷章][\d零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8})[ 　]{0,4}.{0,30}$',
    enabled: true,
    order: 16,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-18',
    name: '顶格标题',
    pattern: r'^\S.{1,20}$',
    enabled: false,
    order: 17,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-19',
    name: '双标题(前向)',
    pattern:
        r'(?<=[ \t　]{0,4})第[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章.{0,30}$(?=[\s　]{0,8}第[\d零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章)',
    enabled: false,
    order: 18,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-20',
    name: '双标题(后向)',
    pattern:
        r'(?<=[ \t　]{0,4}第[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章.{0,30}$[\s　]{0,8})第[\d零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章.{0,30}$',
    enabled: false,
    order: 19,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-21',
    name: '书名 括号 序号',
    pattern:
        r'^[一-龥]{1,20}[ 　\t]{0,4}[(（][\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}[)）][ 　\t]{0,4}$',
    enabled: true,
    order: 20,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-22',
    name: '书名 序号',
    pattern:
        r'^[一-龥]{1,20}[ 　\t]{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}[ 　\t]{0,4}$',
    enabled: true,
    order: 21,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-23',
    name: '特定字符 标题 特定符号',
    pattern: r'(?<=\={3,6}).{1,40}?(?=\=)',
    enabled: false,
    order: 22,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-24',
    name: '字数分割 分节阅读',
    pattern:
        r'(?<=[ 　\t]{0,4})(?:.{0,15}分[页节章段]阅读[-_ ]|第\s{0,4}[\d零一二两三四五六七八九十百千万]{1,6}\s{0,4}[页节]).{0,30}$',
    enabled: true,
    order: 23,
    caseSensitive: true,
  ),
  ChapterSplitRule(
    id: 'legado_-25',
    name: '通用规则',
    pattern:
        r'^.{0,6}(?:[引楔]子|正文(?!完|结)|[引序前]言|[序终]章|扉页|[上中下][部篇卷]|卷首语|后记|尾声|番外|={2,4}|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|页[、 　]|集(?![合和])|部(?![分是门落])|篇(?!张))).{0,40}$|^.{0,6}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟a-z]{1,8}[、. 　].{0,20}$',
    enabled: false,
    order: 24,
    caseSensitive: false,
  ),
  ChapterSplitRule(
    id: 'anx_cn_only_numeric',
    name: 'Chinese (第X章)',
    pattern: r'^\s*第[一二三四五六七八九十零〇百千万两0123456789]+章(?:[ ：:.-].*)?$',
    enabled: true,
    order: 25,
    caseSensitive: false,
  ),
  ChapterSplitRule(
    id: 'anx_en_chapter_number',
    name: 'English (Chapter N)',
    pattern: r'^\s*chapter\s+\d+(?:[ .:-].*)?$',
    enabled: true,
    order: 26,
    caseSensitive: false,
  ),
  ChapterSplitRule(
    id: 'anx_en_volume_number',
    name: 'English (Volume/Book)',
    pattern: r'^\s*(volume|book)\s+\d+(?:[ .:-].*)?$',
    enabled: true,
    order: 27,
    caseSensitive: false,
  ),
  ChapterSplitRule(
    id: 'anx_default_chapter_rule',
    name: 'Default (mixed languages)',
    pattern:
        r'^(?:(.+[ 　]+)|())(第[一二三四五六七八九十零〇百千万两0123456789]+[章卷]|卷[一二三四五六七八九十零〇百千万两0123456789]+|chap(?:ter)\.?|vol(?:ume)?\.?|book|bk)(?:[ 　]+(?:\S.*)?)?[ 　]*$',
    enabled: true,
    order: 28,
    caseSensitive: false,
  ),
];
