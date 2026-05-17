from ultralytics import YOLO
import os

# The actual path where YOLO saved the weights
best_model_path = os.path.join('runs', 'detect', 'training_runs', 'chinese_dataset_run', 'weights', 'best.pt')

if os.path.exists(best_model_path):
    print(f"Loading model from {best_model_path}...")
    model = YOLO(best_model_path)
    
    print("Exporting to TorchScript...")
    # This will create best.torchscript in the same weights folder
    exported_path = model.export(format='torchscript')
    
    print(f"Successfully exported to: {exported_path}")
else:
    print(f"Error: Could not find model at {best_model_path}")
