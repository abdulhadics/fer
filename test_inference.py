import os
from ultralytics import YOLO
import glob

def main():
    # 1. Load the trained model
    model_path = os.path.join('runs', 'detect', 'training_runs', 'chinese_dataset_run', 'weights', 'best.pt')
    
    if not os.path.exists(model_path):
        print(f"Error: Trained model not found at {model_path}")
        return

    print(f"Loading model from {model_path}...")
    model = YOLO(model_path)

    # 2. Find a test image
    test_images = glob.glob('datasetchinese/test/images/*.jpg')
    if not test_images:
        print("No test images found in datasetchinese/test/images/")
        return
    
    test_image = test_images[0]
    print(f"Running inference on: {test_image}")

    # 3. Run prediction
    # save=True will save the result image in runs/detect/predict/
    results = model.predict(source=test_image, save=True, conf=0.25)

    print("\n--- Inference Results ---")
    for result in results:
        # Get the detection classes and names
        for box in result.boxes:
            class_id = int(box.cls[0])
            conf = float(box.conf[0])
            name = result.names[class_id]
            print(f"Detected: {name} (Confidence: {conf:.2f})")
    
    print("\nInference complete! The visual result has been saved in the 'runs/detect' directory.")

if __name__ == "__main__":
    main()
