# Project Report: AI Facial Emotion Recognition Tracker

---

## 1. Topic Selection

**Topic:** Real-Time Facial Emotion Recognition using Edge AI.

**Problem Statement:** Developing a lightweight, real-time application capable of detecting and classifying human facial emotions from a live camera feed — without relying on any cloud infrastructure or internet connection.

**Motivation & Real-World Significance:**
Emotion recognition is a critical frontier in Human-Computer Interaction (HCI). It has direct real-world applications in:
- **Mental health monitoring:** Passively tracking mood trends over time to support early intervention.
- **Customer experience analysis:** Understanding user sentiment during product interactions.
- **Assistive technology:** Helping individuals with autism spectrum disorders interpret social cues.
- **Adaptive interfaces:** Adjusting UI behavior (music, lighting, notifications) based on the user's emotional state.

By executing the ML model directly on the device (edge inference) rather than streaming video to a cloud API, we ensure strict user privacy, zero network latency, and full offline capability.

---

## 2. Dataset

**Source:** Roboflow Universe  
**URL:** https://universe.roboflow.com/abduls-workspace-0n3zn/-u1wvm-aakfd/dataset/1  
**License:** CC BY 4.0  
**Export Date:** May 16, 2026  

| Property | Value |
|----------|-------|
| **Total Images** | **539** |
| **Training Set** | 377 images |
| **Validation Set** | 108 images |
| **Test Set** | 54 images |
| **Annotation Format** | YOLO v5 PyTorch (bounding box: `x_center, y_center, width, height` + class ID) |
| **Image Type** | RGB photographs of human faces |
| **Number of Classes** | 8 |

**Target Classes (8):**

| Class ID | Label |
|----------|-------|
| 0 | Bored |
| 1 | Disgust |
| 2 | Fear |
| 3 | Happy |
| 4 | Neutral |
| 5 | Sad |
| 6 | Surprise |
| 7 | people-Emotion |

The dataset contains faces captured across various lighting conditions, angles, and demographics. Each image is annotated with bounding boxes localizing the face and labeling the expressed emotion.

---

## 3. Data Preprocessing

The following preprocessing was applied to the raw images **by Roboflow before export**:
- **Auto-Orientation:** EXIF orientation metadata was stripped and pixel data was physically rotated to the correct upright position.
- **Resizing:** All images were resized (stretched) to a uniform **640×640** pixel resolution to match the YOLOv8 input layer.

**No image augmentation techniques were applied by Roboflow** at the dataset level. However, YOLOv8's built-in training augmentation pipeline was active during training (see Section 4).

**Additional preprocessing performed in code:**
- **Normalization:** Pixel values (0–255) are internally scaled to `[0, 1]` by the YOLOv8 training loop to ensure gradient stability during backpropagation.
- **Categorical Encoding:** String emotion labels were mapped to zero-indexed integer class IDs (0–7) as defined in `data.yaml`.
- **Data Splitting:** The dataset was pre-split into `train/` (377 images, ~70%), `valid/` (108 images, ~20%), and `test/` (54 images, ~10%) directories.

---

## 4. Model Training

**Algorithm:** YOLOv8 Nano (`yolov8n.pt`) — a single-stage object detection architecture from Ultralytics. The Nano variant was chosen specifically for its minimal parameter count, making it suitable for real-time on-device inference on mobile hardware.

**Transfer Learning:** The model was initialized with COCO-pretrained weights. The lower convolutional layers had already learned generalizable visual features (edges, textures, shapes), allowing the model to converge faster on our small 377-image training set.

**Full Training Configuration (from `args.yaml`):**

| Parameter | Value |
|-----------|-------|
| Epochs | 20 |
| Batch Size | 8 |
| Image Size | 640×640 |
| Device | CPU |
| Workers | 1 |
| Optimizer | Auto (SGD with momentum) |
| Learning Rate (initial) | 0.01 |
| Learning Rate (final) | 0.01 |
| Momentum | 0.937 |
| Weight Decay | 0.0005 |
| Warmup Epochs | 3.0 |
| Warmup Momentum | 0.8 |
| Warmup Bias LR | 0.1 |
| Mosaic Augmentation | 1.0 (enabled, disabled at epoch 10) |
| Horizontal Flip | 0.5 probability |
| HSV Hue Shift | 0.015 |
| HSV Saturation Shift | 0.7 |
| HSV Value Shift | 0.4 |
| Scale | 0.5 |
| Translation | 0.1 |
| Erasing | 0.4 |
| Mixup | 0.0 (disabled) |
| Seed | 0 (deterministic) |
| AMP (Mixed Precision) | true |

**Total Training Time:** ~3,880 seconds (**~64.7 minutes**) on CPU.

**Deployment Export:** The best checkpoint weights (`best.pt`) were exported to the **TorchScript** format. TorchScript serializes the model graph into a self-contained file (`.torchscript`) that runs via a C++ runtime, removing all Python dependencies. This is loaded in the Flutter mobile app via the `pytorch_lite` package.

---

## 5. Model Evaluation

### 5.1 Final Metrics (Epoch 20 — Validation Set)

| Metric | Value |
|--------|-------|
| **Precision (B)** | **0.290** |
| **Recall (B)** | **0.776** |
| **mAP@50** | **0.255** |
| **mAP@50-95** | **0.171** |
| **Box Loss (val)** | 1.228 |
| **Classification Loss (val)** | 2.066 |
| **DFL Loss (val)** | 1.201 |

### 5.2 Epoch-by-Epoch Metric Progression

| Epoch | Precision | Recall | mAP@50 | mAP@50-95 | Train Box Loss | Train Cls Loss |
|-------|-----------|--------|--------|-----------|---------------|---------------|
| 1 | 0.006 | 0.997 | 0.220 | 0.126 | 1.716 | 4.196 |
| 5 | 0.296 | 0.752 | 0.198 | 0.119 | 1.343 | 2.544 |
| 10 | 0.272 | 0.490 | 0.192 | 0.117 | 1.275 | 2.184 |
| 15 | 0.295 | 0.710 | 0.228 | 0.153 | 1.220 | 2.137 |
| **16** | **0.293** | **0.705** | **0.264** | **0.178** | 1.198 | 2.078 |
| 20 | 0.290 | 0.776 | 0.255 | 0.171 | 1.126 | 1.989 |

> **Note:** The best mAP@50 score (**0.264**) and best mAP@50-95 (**0.178**) were actually achieved at **Epoch 16**, not Epoch 20. The model used the best checkpoint (highest mAP@50-95) for deployment.

### 5.3 Visualizations

**Training Curves:**

![Training Results](d:/hive/runs/detect/training_runs/chinese_dataset_run/results.png)

*The training curves show continuous decrease in all three loss components (box, classification, DFL) over 20 epochs. However, precision and mAP metrics plateau and fluctuate after epoch 10, indicating the model would benefit from additional epochs or a larger dataset.*

**Confusion Matrix:**

![Confusion Matrix](d:/hive/runs/detect/training_runs/chinese_dataset_run/confusion_matrix.png)

*The confusion matrix reveals class-level performance. Some emotion classes (e.g., Happy, Neutral) are recognized more reliably, while rarer classes (Fear, Disgust) are frequently confused with each other or with the background.*

**Normalized Confusion Matrix:**

![Normalized Confusion Matrix](d:/hive/runs/detect/training_runs/chinese_dataset_run/confusion_matrix_normalized.png)

*The normalized version shows per-class recall rates, highlighting exactly which emotions the model struggles to distinguish.*

**Sample Validation Predictions:**

![Validation Predictions](d:/hive/runs/detect/training_runs/chinese_dataset_run/val_batch0_pred.jpg)

*Sample batch from the validation set showing the model's bounding box localization and emotion classification on unseen data.*

**Label Distribution:**

![Label Distribution](d:/hive/runs/detect/training_runs/chinese_dataset_run/labels.jpg)

*Distribution of class labels and bounding box positions across the training set. This reveals any class imbalances in the dataset.*

---

## 6. Results Analysis & Conclusion

### 6.1 Key Findings

- **High Recall, Low Precision:** The model achieved **77.6% recall** but only **29.0% precision**. This means it successfully detects the vast majority of faces present in the frame, but frequently assigns incorrect emotion labels or generates false positive detections on non-face regions.
- **Modest mAP Scores:** mAP@50 of **25.5%** and mAP@50-95 of **17.1%** are below production-grade thresholds (typically >50% mAP@50 for deployment). This is expected given the constraints: only 377 training images and 20 epochs on CPU.
- **Peak Performance at Epoch 16:** The model's best checkpoint occurred at epoch 16 (mAP@50 = 0.264), after which validation metrics slightly declined — a mild sign of overfitting in the final epochs.
- **Loss Convergence:** All three loss functions (box, classification, DFL) showed steady downward trends throughout training, confirming the model was actively learning and had not stagnated.

### 6.2 Strengths

- **Privacy-First Architecture:** Fully offline, on-device inference ensures camera frames are processed and discarded locally — no data ever leaves the device.
- **Real-Time Capable:** The YOLOv8 Nano architecture's small parameter count enables frame processing within 1-second intervals on mobile hardware.
- **End-to-End Pipeline:** The project demonstrates a complete ML pipeline from dataset → training → export → mobile deployment, using industry-standard tools (Ultralytics, TorchScript, Flutter).
- **Persistent Logging:** Detected emotions are stored locally via Hive (a lightweight NoSQL database), enabling mood trend analysis over time.

### 6.3 Limitations

- **Small Dataset Size:** 539 total images (377 for training) is relatively small for an 8-class object detection task. State-of-the-art emotion detectors typically train on 10,000+ images.
- **Class Imbalance:** Emotions like 'Fear' and 'Disgust' have fewer samples than 'Happy' or 'Neutral', biasing the model toward majority classes.
- **CPU-Only Training:** Training on CPU limited us to 20 epochs in ~65 minutes. GPU-accelerated training would allow 100+ epochs with larger batch sizes, significantly improving convergence.
- **Environmental Sensitivity:** Detection accuracy degrades in extreme low-light conditions, heavy backlighting, or severe head rotation angles.
- **No Model Comparison:** Only YOLOv8 Nano was evaluated. Comparing against alternatives (YOLOv5n, MobileNet-SSD, or a simple CNN classifier) would provide stronger evidence for the architecture choice.

### 6.4 Future Work

- Expand the dataset to 5,000+ images using additional Roboflow sources and manual annotation.
- Apply oversampling / SMOTE-style techniques to balance minority emotion classes.
- Train for 100+ epochs on a GPU (Google Colab, etc.) to achieve higher mAP convergence.
- Benchmark against YOLOv5 Nano and EfficientDet-Lite for a proper model comparison.
- Add per-class precision/recall breakdown via `model.val()` to identify individual class weaknesses.
