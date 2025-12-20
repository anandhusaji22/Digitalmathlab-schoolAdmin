const {
    onCall,
    HttpsError
} = require('firebase-functions/v2/https');
const {
    setGlobalOptions
} = require('firebase-functions/v2');
const admin = require('firebase-admin');
const {
    PDFDocument,
    rgb,
    degrees,
    StandardFonts
} = require('pdf-lib');

admin.initializeApp();

// Set global options for all functions
setGlobalOptions({
    maxInstances: 10,
    timeoutSeconds: 540,
    memory: '1GiB',
});

/**
 * Firebase Function to edit PDF with watermark and logo
 * Replaces the Node.js server functionality
 */
exports.editPDF = onCall(async (request) => {
    const data = request.data;
    const context = request.auth;
    try {
        // Verify authentication
        if (!context) {
            throw new HttpsError(
                'unauthenticated',
                'User must be authenticated to edit PDFs'
            );
        }

        const {
            pdfUrl, // Firebase Storage URL of the original PDF
            pdfStoragePath, // Alternative: Firebase Storage path
            watermarkText,
            logoBase64,
            logoPosition,
            watermarkPosition,
            watermarkOpacity,
            watermarkLogoBase64, // Logo for watermark (rotated)
            name, // School name for header/footer
            schoolId,
            schoolName,
            classId,
            className,
            title,
            description,
            originalPdfId
        } = data;

        if (!pdfUrl && !pdfStoragePath) {
            throw new HttpsError(
                'invalid-argument',
                'Either pdfUrl or pdfStoragePath must be provided'
            );
        }

        // Get Firebase Storage bucket
        const bucket = admin.storage().bucket();

        // Download PDF from Firebase Storage
        let pdfBytes;
        if (pdfStoragePath) {
            // Use storage path directly
            const file = bucket.file(pdfStoragePath);
            const [fileBuffer] = await file.download();
            pdfBytes = fileBuffer;
        } else {
            // Extract path from URL or download from URL
            try {
                // Try to extract storage path from URL
                const urlMatch = pdfUrl.match(/\/o\/(.+)\?/);
                if (urlMatch) {
                    const storagePath = decodeURIComponent(urlMatch[1]);
                    const file = bucket.file(storagePath);
                    const [fileBuffer] = await file.download();
                    pdfBytes = fileBuffer;
                } else {
                    // Download from public URL
                    const https = require('https');
                    const http = require('http');
                    const url = require('url');
                    const parsedUrl = url.parse(pdfUrl);
                    const client = parsedUrl.protocol === 'https:' ? https : http;

                    pdfBytes = await new Promise((resolve, reject) => {
                        client.get(pdfUrl, (res) => {
                            const chunks = [];
                            res.on('data', (chunk) => chunks.push(chunk));
                            res.on('end', () => resolve(Buffer.concat(chunks)));
                            res.on('error', reject);
                        });
                    });
                }
            } catch (error) {
                throw new HttpsError(
                    'internal',
                    `Failed to download PDF: ${error.message}`
                );
            }
        }

        // Load PDF document
        const pdfDoc = await PDFDocument.load(pdfBytes);
        const pages = pdfDoc.getPages();
        const {
            width,
            height
        } = pages[0].getSize();

        // Embed logo for header (if provided)
        let headerLogoImage = null;
        if (watermarkLogoBase64) {
            try {
                const logoBytes = Buffer.from(watermarkLogoBase64, 'base64');
                try {
                    headerLogoImage = await pdfDoc.embedPng(logoBytes);
                } catch (e) {
                    try {
                        headerLogoImage = await pdfDoc.embedJpg(logoBytes);
                    } catch (e2) {
                        console.error('Failed to embed logo for header');
                    }
                }
            } catch (error) {
                console.error('Error embedding header logo:', error);
            }
        }

        // Add watermark logo image to all pages (if provided)
        if (watermarkLogoBase64) {
            try {
                const watermarkLogoBytes = Buffer.from(watermarkLogoBase64, 'base64');
                let watermarkLogoImage;

                // Try to embed as PNG first (preserves transparency), then JPEG
                try {
                    watermarkLogoImage = await pdfDoc.embedPng(watermarkLogoBytes);
                } catch (e) {
                    try {
                        watermarkLogoImage = await pdfDoc.embedJpg(watermarkLogoBytes);
                    } catch (e2) {
                        throw new Error('Failed to embed image. Please use PNG or JPEG format.');
                    }
                }

                const opacity = watermarkOpacity || 0.3;
                const position = watermarkPosition || 'center';
                const watermarkDims = watermarkLogoImage.scale(0.4); // 40% of original size

                pages.forEach((page) => {
                    const {
                        width: pageWidth,
                        height: pageHeight
                    } = page.getSize();
                    let x = 0;
                    let y = 0;

                    // Calculate position for watermark logo
                    if (position === 'center') {
                        const rotationAngle = -45;
                        const radians = (rotationAngle * Math.PI) / 180;
                        const cosVal = Math.cos(radians);
                        const sinVal = Math.sin(radians);
                        const imageCenterX = watermarkDims.width / 2;
                        const imageCenterY = watermarkDims.height / 2;
                        const pageCenterX = pageWidth / 2;
                        const pageCenterY = pageHeight / 2;

                        x = pageCenterX - (imageCenterX * cosVal - imageCenterY * sinVal);
                        y = pageCenterY - (imageCenterX * sinVal + imageCenterY * cosVal);
                    } else if (position === 'top-left') {
                        x = pageWidth * 0.1;
                        y = pageHeight * 0.9;
                    } else if (position === 'top-right') {
                        x = pageWidth * 0.9 - watermarkDims.width;
                        y = pageHeight * 0.9;
                    } else if (position === 'bottom-left') {
                        x = pageWidth * 0.1;
                        y = pageHeight * 0.1;
                    } else if (position === 'bottom-right') {
                        x = pageWidth * 0.9 - watermarkDims.width;
                        y = pageHeight * 0.1;
                    }

                    // Draw watermark logo with rotation and opacity
                    page.drawImage(watermarkLogoImage, {
                        x: x,
                        y: y,
                        width: watermarkDims.width,
                        height: watermarkDims.height,
                        opacity: Math.max(0.2, Math.min(0.8, opacity)),
                        rotate: degrees(-45),
                    });
                });
            } catch (error) {
                console.error('Error adding watermark logo:', error);
            }
        }

        // Add header with logo + name (centered) and footer with name (centered) to all pages
        if (name && name.trim()) {
            const helveticaBoldFont = await pdfDoc.embedFont(StandardFonts.HelveticaBold);

            pages.forEach((page) => {
                const {
                    width: pageWidth,
                    height: pageHeight
                } = page.getSize();

                // Header: Logo + Name (centered at top)
                const headerY = pageHeight - 50;
                const headerFontSize = 24;
                const spacing = 10;

                if (headerLogoImage) {
                    const headerLogoDims = headerLogoImage.scale(0.08);
                    const nameTextWidth = name.trim().length * (headerFontSize * 0.6);
                    const totalWidth = headerLogoDims.width + spacing + nameTextWidth;
                    const startX = (pageWidth - totalWidth) / 2;
                    const logoY = headerY - headerLogoDims.height / 2;

                    page.drawImage(headerLogoImage, {
                        x: startX,
                        y: logoY,
                        width: headerLogoDims.width,
                        height: headerLogoDims.height,
                    });

                    page.drawText(name.trim(), {
                        x: startX + headerLogoDims.width + spacing,
                        y: headerY - headerFontSize / 2,
                        size: headerFontSize,
                        color: rgb(0, 0, 0),
                        font: helveticaBoldFont,
                    });
                } else {
                    const nameTextWidth = name.trim().length * (headerFontSize * 0.6);
                    page.drawText(name.trim(), {
                        x: (pageWidth - nameTextWidth) / 2,
                        y: headerY - headerFontSize / 2,
                        size: headerFontSize,
                        color: rgb(0, 0, 0),
                        font: helveticaBoldFont,
                    });
                }

                // Footer: Name (centered at bottom)
                const footerY = 30;
                const footerFontSize = 12;
                const footerTextWidth = name.trim().length * (footerFontSize * 0.6);
                page.drawText(name.trim(), {
                    x: (pageWidth - footerTextWidth) / 2,
                    y: footerY - footerFontSize / 2,
                    size: footerFontSize,
                    color: rgb(0, 0, 0),
                });
            });
        }

        // Add watermark text to all pages
        if (watermarkText) {
            const opacity = watermarkOpacity || 0.3;
            const position = watermarkPosition || 'center';

            pages.forEach((page) => {
                const {
                    width: pageWidth,
                    height: pageHeight
                } = page.getSize();
                let x = pageWidth / 2;
                let y = pageHeight / 2;

                if (position === 'top-left') {
                    x = pageWidth * 0.2;
                    y = pageHeight * 0.9;
                } else if (position === 'top-right') {
                    x = pageWidth * 0.8;
                    y = pageHeight * 0.9;
                } else if (position === 'bottom-left') {
                    x = pageWidth * 0.2;
                    y = pageHeight * 0.1;
                } else if (position === 'bottom-right') {
                    x = pageWidth * 0.8;
                    y = pageHeight * 0.1;
                }

                const textSize = 50;
                const textWidth = watermarkText.length * (textSize * 0.6);

                page.drawText(watermarkText, {
                    x: x - (textWidth / 2),
                    y: y - (textSize / 2),
                    size: textSize,
                    color: rgb(0.7, 0.7, 0.7),
                    opacity: opacity,
                    rotate: degrees(-45),
                });
            });
        }

        // Add logo to all pages (if provided separately)
        if (logoBase64) {
            try {
                const logoBytes = Buffer.from(logoBase64, 'base64');
                let logoImage;

                try {
                    logoImage = await pdfDoc.embedPng(logoBytes);
                } catch (e) {
                    logoImage = await pdfDoc.embedJpg(logoBytes);
                }

                const logoDims = logoImage.scale(0.2);
                const position = logoPosition || 'top-right';

                pages.forEach((page) => {
                    const {
                        width: pageWidth,
                        height: pageHeight
                    } = page.getSize();
                    let x = 0;
                    let y = 0;

                    if (position === 'top-left') {
                        x = 20;
                        y = pageHeight - logoDims.height - 20;
                    } else if (position === 'top-right') {
                        x = pageWidth - logoDims.width - 20;
                        y = pageHeight - logoDims.height - 20;
                    } else if (position === 'bottom-left') {
                        x = 20;
                        y = 20;
                    } else if (position === 'bottom-right') {
                        x = pageWidth - logoDims.width - 20;
                        y = 20;
                    }

                    page.drawImage(logoImage, {
                        x: x,
                        y: y,
                        width: logoDims.width,
                        height: logoDims.height,
                    });
                });
            } catch (error) {
                console.error('Error adding logo:', error);
            }
        }

        // Save the modified PDF
        const modifiedPdfBytes = await pdfDoc.save();

        // Upload edited PDF to Firebase Storage
        const timestamp = Date.now();
        const fileName = `pdfs/generated-${timestamp}-${Math.round(Math.random() * 1E9)}.pdf`;
        const file = bucket.file(fileName);

        await file.save(modifiedPdfBytes, {
            metadata: {
                contentType: 'application/pdf',
            },
        });

        // Make file publicly readable (optional, adjust based on your security needs)
        await file.makePublic();

        // Get public URL
        const publicUrl = `https://storage.googleapis.com/${bucket.name}/${fileName}`;

        // Save metadata to Firestore
        const db = admin.firestore();
        const pdfData = {
            schoolId: schoolId || null,
            schoolName: schoolName || null,
            classId: classId || null,
            className: className || null,
            title: title || 'Generated PDF',
            description: description || '',
            fileName: fileName,
            url: publicUrl,
            uploadedAt: admin.firestore.FieldValue.serverTimestamp(),
            generated: true,
            originalPdfId: originalPdfId || null,
        };

        const docRef = await db.collection('pdfs').add(pdfData);

        return {
            success: true,
            message: 'PDF edited successfully',
            pdfId: docRef.id,
            url: publicUrl,
            fileName: fileName,
            size: modifiedPdfBytes.length,
        };
    } catch (error) {
        console.error('Error editing PDF:', error);
        if (error instanceof HttpsError) {
            throw error;
        }
        throw new HttpsError(
            'internal',
            `Failed to edit PDF: ${error.message}`
        );
    }
});