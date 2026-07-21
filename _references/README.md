# 参考项目分析

## 已下载

### imu_x_fusion (C++ ROS)
- **路径**: `_references/imu_x_fusion/`
- **核心价值**: ESKF (Error State Kalman Filter) 完整实现
- **关键文件**:
  - `include/common/state.hpp` — 15维 error-state 定义 (p, v, θ, ba, bg)
  - `include/sensor/imu.hpp` — IMU 传播 + 重力对齐初始化 (`init_rot_from_imudata`)
  - `include/estimator/ekf.hpp` — EKF 核心: predict + update_K + update_P
  - `include/estimator/ukf.hpp` — UKF (Unscented Kalman Filter) 完整实现
- **可借鉴**: Watch+Vision 融合的 ESKF 架构可以照搬

## 线上分析 (克隆失败，通过 API 查看代码)

### Basketball-Shot-Classification (Python)
- **URL**: https://github.com/NouranEl-Salmawy/Basketball-Shot-Classification
- **核心价值**: 手腕 IMU → 投篮分类，94.5% 准确率
- **关键方法论**:
  1. **四元数地球坐标系变换** (`rotate_acceleration`): 将本地加速度旋转到全局 Earth Frame，提取垂直方向能量
  2. **自适应分段** (`SHOT_THRESHOLD = 11.5`): 基于加速度峰值检测 + 动态 2s 窗口
  3. **200+ 特征工程**: 时域 (mean/std/skew/kurtosis)、频域 (FFT dominant freq)、生物力学特征 (Effort Ratio, Jerk, Release Angle)
  4. **分类器**: SVC 最优 (F1-Score)，推理延迟低，适合移动端
- **可借鉴**: 四元数 Earth-frame 变换可以直接用到 KineticCore 的 Math 模块

### ARKit-Sampler (Swift)
- **URL**: https://github.com/shu223/ARKit-Sampler
- **核心价值**: ARKit 各功能的 Swift 实现参考
- **不足**: 没有 body tracking 示例 (需要 iOS 13+ `ARBodyTrackingConfiguration`)
- **可借鉴**: ARKit 初始化、SceneKit 渲染的代码模式

### BioSLAM (C++)
- **URL**: https://github.com/tmcg0/bioslam
- **核心价值**: 因子图优化 (GTSAM) 做 IMU-only 全身姿态
- **替代方案**: 除了 ESKF，因子图优化是另一种融合思路

### SlimeVR (Kotlin/Java)
- **URL**: https://github.com/SlimeVR/SlimeVR-Server
- **核心价值**: 多 IMU 全身追踪的商用级实现
- **可借鉴**: T-pose 标定、传感器融合 pipeline、BVH 导出
