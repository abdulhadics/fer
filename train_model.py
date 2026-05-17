import os
from ultralytics import YOLO

def main():
    # 1. Load the YOLOv8 Nano model (pretrained)
    # This will download the yolov8n.pt weights if they don't exist locally
    print("Initializing YOLOv8n model...")
    model = YOLO('yolov8n.pt')

    # 2. Define the path to the data.yaml file
    data_yaml_path = os.path.join('datasetchinese', 'data.yaml')

    # 3. Start the training process with safety limits for low-resource hardware
    # device='cpu': Forces training on the CPU to avoid GPU OOM or driver issues
    # batch=8: Keeps memory usage low
    # workers=1: Prevents multiprocessing overhead/crashes on Windows/low-RAM
    # epochs=20: Quick initial training run
    print(f"Starting training on {data_yaml_path}...")
    results = model.train(
        data=data_yaml_path,
        epochs=20,
        batch=8,
        workers=1,
        device='cpu',
        project='training_runs',
        name='chinese_dataset_run'
    )

    print("Training complete!")

    # 4. Export the model to a mobile-friendly format (TorchScript)
    # TorchScript is widely supported by the pytorch_lite package in Flutter
    print("Exporting model to TorchScript format for mobile deployment...")
    # Use the best weights from the training run
    best_model_path = os.path.join('runs', 'detect', 'training_runs', 'chinese_dataset_run', 'weights', 'best.pt')
    best_model = YOLO(best_model_path)
    
    # Exporting...
    # format='torchscript' produces a .torchscript file
    # format='tflite' is also an option if you prefer TFLite for Flutter
    exported_path = best_model.export(format='torchscript')
    
    print(f"Model exported successfully: {exported_path}")
    print("\nNext Steps:")
    print(f"1. Locate your exported model in: {exported_path}")
    print("2. Copy this file into your Flutter app's assets folder.")
    print("3. Update your pubspec.yaml and use the pytorch_lite package to load it.")

if __name__ == "__main__":
    main()
