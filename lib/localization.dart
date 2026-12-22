/// Chinese-first display helpers. The pipeline ships Chinese fields, and these
/// maps cover older cached editions plus brand names and feed tags.
bool hasCjk(String value) => RegExp(r'[\u3400-\u9fff]').hasMatch(value);

const Map<String, String> sourceNamesZh = {
  'The Verge · AI': '美国科技媒体 The Verge · AI',
  'Ars Technica · AI': 'Ars Technica · AI 频道',
  'The Decoder': 'The Decoder 科技',
  'TechCrunch · AI': 'TechCrunch 创投科技',
  'MIT Technology Review': '麻省理工科技评论',
  'Google DeepMind': '谷歌 DeepMind',
  'Hugging Face': '抱抱脸（Hugging Face）',
  'AWS Machine Learning': '亚马逊云科技机器学习',
  'Google AI Blog': '谷歌 AI 博客',
  'Berkeley AI Research': '伯克利 AI 研究',
  'MarkTechPost': 'MarkTechPost 技术资讯',
  'NVIDIA Deep Learning': '英伟达深度学习',
  'OpenAI': 'OpenAI（开放人工智能）',
  '量子位': '量子位',
};

String localizedSourceName(String name, {String zh = ''}) {
  if (zh.trim().isNotEmpty) return zh.trim();
  return sourceNamesZh[name] ?? (hasCjk(name) ? name : '$name 科技');
}

const Map<String, String> categoryLabelsZh = {
  'models': '模型与研究',
  'product': '产品与工具',
  'chips': '芯片与算力',
  'policy': '政策与社会',
  'robotics': '机器人',
  'open_source': '开源',
  'industry': '产业',
};

String localizedCategoryLabel(String key, String fallback) {
  return categoryLabelsZh[key] ?? (hasCjk(fallback) ? fallback : '产业');
}

const Map<String, String> tagLabelsZh = {
  'Analysis': '分析',
  'Report': '报道',
  'Policy': '政策',
  'News': '新闻',
  'Release': '发布',
  'Science': '科学',
  'Research': '研究',
  'Product': '产品',
  'Publication': '出版物',
  'Gaming': '游戏',
  'Games': '游戏',
  'Entertainment': '娱乐',
  'Chatbots': '聊天机器人',
  'Search': '搜索',
  'Robotics': '机器人',
  'Open Source': '开源',
  'AI research': 'AI 研究',
  'AI and society': 'AI 与社会',
  'AI in healthcare': '医疗中的 AI',
  'ai safety': 'AI 安全',
  'ai data centers': 'AI 数据中心',
  'data centers': '数据中心',
  'data center protests': '数据中心抗议',
  'ai overviews': 'AI 概览',
  'Large Language Model': '大语言模型',
  'Language Model': '语言模型',
  'Agentic AI': '智能体 AI',
  'AI Agents': 'AI 智能体',
  'For Devs': '开发者',
  'Enterprise AI': '企业 AI',
  'Harness': '评测工具链',
  'Technical How-to': '技术指南',
  'Customer Solutions': '客户案例',
  'photovoltaic power': '光伏发电',
  'photovoltaics': '光伏',
  'physical AI': '实体 AI',
  'robots': '机器人',
  'solar farm': '太阳能电站',
  'notre dame': '圣母大学',
  'philosophy': '哲学',
  'App': '应用',
  'The Algorithm': '算法专栏',
};

String localizedTag(String tag) => tagLabelsZh[tag] ?? tag;

String localizedAuthor(String author) => hasCjk(author) ? author : '';
