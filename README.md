# MRead - manga reader

## Idea

An application that crawls multiple manga websites to collect and organize chapters, making them available for offline reading on Android and iOS devices.

## Motivation

Keeping up with manga across different websites can be tedious — jumping between sources, checking for new chapters, and remembering where you left off. This app brings everything into one place, allowing you to track, download, and read your favorite manga seamlessly.<br/>
The goal is simple: once you’ve added the manga you like, you can continue reading anytime, even without an internet connection. No extra steps, No distractions.

## Getting started

```bash
./init.sh                # install api, to-pdf, template + build the template
./init.sh --manager      # additionally install the manager packages
./start.sh               # run the api (http://localhost:8000)
./start.sh --manager-api --manager-front   # run the manager instead
```

## Sections

### [Manga to PDF document](to-pdf/README.md)

Embed all images into single [manga name].pdf file, so eBook readers can open it and read.

#### Features

- Embeds all chapter images into one PDF
- Optional clickable “Introduction” / table of contents
- Cover detection
- Image repair via Sharp when needed
- Chunked writing for large files

<img src="media/pdf-demo.jpg" width="600px" />

[![Demo](media/pdf-demo.gif)](media/pdf-demo.mp4)

### [Manager](manager/README.md)

A server-side component responsible for managing manga sources. It allows adding new manga via links and metadata, automatically checking for available chapters, and downloading them in bulk.

#### Features

- Downloading chapters and images from different websites, configured per-domain via CSS selectors
- Per-site handling of pagination, scroll-loading and custom image extraction
- Adding new manga via link and metadata, with cover upload
- Automatic checking for available chapters and bulk downloading into the library folders

[![Demo](media/manager-demo.gif)](media/manager-demo.mp4)

### [API](api/README.md)

A backend service that exposes the downloaded manga library through a structured API, enabling client applications to fetch manga lists, chapters, and updates efficiently.

#### Features

- Exposes manga list, chapter list and page image endpoints for client apps
- Shares images directly from the downloaded manga folders, served as static files
- Serves the built template UI to open the library in any browser

### Template

A flexible layer used to manage and update the WebView content for both Android and iOS applications, ensuring a consistent reading experience across platforms.

#### Features

- The same UI on all devices: one WebView interface shared by Android, iOS and browser
- Built into a single self-contained HTML file that the api serves
- Updates the reading interface without releasing a new app build

### Flutter

A cross-platform application built with Flutter, providing a unified interface for Android and iOS. It supports development mode for testing and delivers a smooth, responsive reading experience.

[![Demo](media/app.gif)](media/app.mp4)
