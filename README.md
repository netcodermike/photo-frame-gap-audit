# Photo Frame Gap Audit

Find missing numbered frames and duplicate frame numbers across photo and animation sequences.

![Sample run from Photo Frame Gap Audit](docs/demo.webp)

## Run

Install PowerShell 7 or newer. Run these commands from the repository root.

```sh
pwsh -NoProfile -File app.ps1 sample.json
```

Replace `sample.json` with a JSON file following the same structure. The app prints a JSON report to standard output.

The digits at the end of the filename stem identify the frame number. Files with the same prefix are grouped, ignoring case and extension. Missing ranges are inferred only between observed endpoints. Duplicates count files after the first occurrence of each number.

Set the optional `group_by_folder` boolean to true to keep same-prefix files from different folders in separate sequences. Both slash styles work. The report includes each folder name in this mode, with an empty name for files in the root.

## Verify

Run `python check.py` with Python 3.11 or newer after the build step when applicable. The check verifies the bundled scenario and confirms that an invalid input returns an error.
