# Kinetic

Apple Watch + iPhone 协同运动分析与 3D 动作重建。

## 项目结构

```
Kinetic/
├── SDKs/                   独立可复用 SDK (SPM Package)
│   ├── KineticCore/        共享基础层：数据模型、数学工具、滤波算法、手势识别
│   ├── KineticWatch/       watchOS：手腕 IMU 数据采集
│   ├── KineticVision/      iOS：视频身体姿态追踪 + 球类/场地检测
│   ├── KineticFusion/      iOS：Watch + Vision 传感器融合
│   └── KineticRender/      iOS：3D 可视化渲染
├── Apps/                   SDK 宿主 App
├── Pipelines/              运动专项业务层（投篮/羽毛球/网球）
├── AI/                     模型训练与推理
├── Tools/                  开发调试工具
├── Tests/                  单元测试
└── _references/            参考开源项目
```

## 开发路线

1. **Phase 1** — 单体验证：Watch 数据采集 + iOS 视频采集 + 离线 3D 回放
2. **Phase 2** — SDK 化 + 实时融合
3. **Phase 3** — 运动专项 + AI 分析

## 环境要求

- Xcode 15+
- iOS 17+ / watchOS 10+
- Swift 5.9+
