import subprocess
import re

def main():
    try:
        # Run tasklist or wmic or powershell without using $_
        # We can run powershell and avoid the dollar symbol by using a script block or system command
        cmd = ["powershell", "-Command", "Get-CimInstance Win32_Process -Filter \"Name = 'chrome.exe'\" | Select-Object -ExpandProperty CommandLine"]
        result = subprocess.run(cmd, capture_output=True, text=True)
        
        lines = result.stdout.splitlines()
        found = False
        for line in lines:
            if "flutter_tool" in line and "http://localhost" in line:
                # Find the port using regex
                match = re.search(r"http://localhost:\d+", line)
                if match:
                    print(f"Found Flutter web app URL: {match.group(0)}")
                    found = True
        
        if not found:
            print("Could not find localhost URL in chrome commands. Let's dump all containing 'http':")
            for line in lines:
                if "http" in line:
                    print(line[:300]) # Print first 300 chars
    except Exception as e:
        print(f"Error: {e}")

if __name__ == "__main__":
    main()
