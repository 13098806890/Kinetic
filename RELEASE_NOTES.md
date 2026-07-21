# Release Notes

## [Unreleased]

### 项目初始化 (2026-07-21)

- 初始化 Git 仓库，配置 `.gitignore`
- 调研并优化项目架构（大纲.md）
  - 确定 3 SDK + 1 Core 的拆分方案
  - 新增 KineticFusion（纯逻辑融合层），分离 KineticRender 的渲染与融合职责
  - 新增 KineticCore（共享基础层）
  - 新增 Pipelines/ 运动业务层
  - 新增 Tools/KineticRecorder（离线录制工具）
- 调研开源生态，无同类项目，确认方向可行
- 拉取参考项目 imu_x_fusion（ESKF 融合算法）
- 分析 Basketball-Shot-Classification（手腕 IMU 投篮分类 94.5%）
- 创建 README.md 和 RELEASE_NOTES.md
- 新增 KineticCore Gesture 模块（手势识别引擎：画圈/画叉/数字 1-4）
- 新增 KineticVision Detection 模块（球类检测、场地检测、场线识别、球体跟踪）
- 新增各模块职责详解（大纲.md 第二部分）
- `_references/imu_x_fusion` 从子模块转为普通目录
- CHANGELOG.md 重命名为 RELEASE_NOTES.md
