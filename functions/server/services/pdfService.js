/**
 * PDF Service
 * Handles PDF manipulation operations (watermarks, logos, headers, footers)
 */

const {
    PDFDocument,
    rgb,
    degrees,
    StandardFonts
} = require('pdf-lib');
const {
    WATERMARK,
    HEADER,
    FOOTER,
    LOGO
} = require('../config/constants');

/**
 * Add watermark logo to PDF pages
 * @param {PDFDocument} pdfDoc - The PDF document
 * @param {Buffer} logoBytes - Logo image bytes
 * @param {string} position - Watermark position (center, top-left, etc.)
 * @param {number} opacity - Watermark opacity (0-1)
 */
async function addWatermarkLogo(pdfDoc, logoBytes, position, opacity) {
    console.log(`💧 addWatermarkLogo called - Logo size: ${logoBytes.length} bytes, Position: ${position}, Opacity: ${opacity}`);

    let watermarkLogoImage;

    // Try to embed as PNG first (preserves transparency), then JPEG
    try {
        watermarkLogoImage = await pdfDoc.embedPng(logoBytes);
        console.log(`✅ Logo embedded as PNG for watermark`);
    } catch (e) {
        try {
            watermarkLogoImage = await pdfDoc.embedJpg(logoBytes);
            console.log(`✅ Logo embedded as JPEG for watermark`);
        } catch (e2) {
            console.error(`❌ Failed to embed logo for watermark: ${e2.message}`);
            throw new Error('Failed to embed image. Please use PNG or JPEG format.');
        }
    }

    const pages = pdfDoc.getPages();
    console.log(`📄 Adding watermark to ${pages.length} pages`);

    const watermarkDims = watermarkLogoImage.scale(WATERMARK.LOGO_SCALE);
    const rotationAngle = WATERMARK.ROTATION_ANGLE;
    const radians = (rotationAngle * Math.PI) / 180;

    console.log(`🔄 Watermark settings - Scale: ${WATERMARK.LOGO_SCALE}, Rotation: ${rotationAngle}°, Size: ${watermarkDims.width}x${watermarkDims.height}`);

    pages.forEach((page) => {
        const {
            width: pageWidth,
            height: pageHeight
        } = page.getSize();
        let x = 0;
        let y = 0;

        // Calculate position for watermark logo
        if (position === 'center') {
            // Complex calculation to center rotated image
            const cos = Math.abs(Math.cos(radians));
            const sin = Math.abs(Math.sin(radians));
            const pageCenterX = pageWidth / 2;
            const pageCenterY = pageHeight / 2;
            const imageCenterX = watermarkDims.width / 2;
            const imageCenterY = watermarkDims.height / 2;

            const cosVal = Math.cos(radians);
            const sinVal = Math.sin(radians);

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
        const finalOpacity = Math.max(0.2, Math.min(0.8, opacity));
        console.log(`🎨 Drawing watermark on page ${pages.indexOf(page) + 1} at (${x.toFixed(2)}, ${y.toFixed(2)}) with opacity ${finalOpacity}`);

        page.drawImage(watermarkLogoImage, {
            x: x,
            y: y,
            width: watermarkDims.width,
            height: watermarkDims.height,
            opacity: finalOpacity,
            rotate: degrees(rotationAngle),
        });
    });
}

/**
 * Add watermark text to PDF pages
 * @param {PDFDocument} pdfDoc - The PDF document
 * @param {string} watermarkText - Text to display as watermark
 * @param {string} position - Watermark position
 * @param {number} opacity - Watermark opacity (0-1)
 */
function addWatermarkText(pdfDoc, watermarkText, position, opacity) {
    const pages = pdfDoc.getPages();

    pages.forEach((page) => {
        const {
            width: pageWidth,
            height: pageHeight
        } = page.getSize();
        let x = pageWidth / 2;
        let y = pageHeight / 2;

        // Adjust position based on watermarkPosition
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

        // Calculate text width for centering
        const textWidth = watermarkText.length * (WATERMARK.TEXT_SIZE * 0.6);

        // Draw rotated watermark text
        page.drawText(watermarkText, {
            x: x - (textWidth / 2),
            y: y - (WATERMARK.TEXT_SIZE / 2),
            size: WATERMARK.TEXT_SIZE,
            color: rgb(0.7, 0.7, 0.7),
            opacity: opacity,
            rotate: degrees(WATERMARK.ROTATION_ANGLE),
        });
    });
}

/**
 * Add header with logo and name to PDF pages
 * @param {PDFDocument} pdfDoc - The PDF document
 * @param {Object} headerLogoImage - Embedded logo image (optional)
 * @param {string} name - Name to display in header
 */
async function addHeader(pdfDoc, headerLogoImage, name) {
    if (!name || !name.trim()) return;

    const helveticaBoldFont = await pdfDoc.embedFont(StandardFonts.HelveticaBold);
    const pages = pdfDoc.getPages();

    pages.forEach((page) => {
        const {
            width: pageWidth,
            height: pageHeight
        } = page.getSize();
        const headerY = pageHeight - HEADER.Y_OFFSET;

        if (headerLogoImage) {
            const headerLogoDims = headerLogoImage.scale(HEADER.LOGO_SCALE);
            const nameTextWidth = name.trim().length * (HEADER.FONT_SIZE * 0.6);
            const totalWidth = headerLogoDims.width + HEADER.SPACING + nameTextWidth;
            const startX = (pageWidth - totalWidth) / 2;
            const logoY = headerY - headerLogoDims.height / 2;

            // Draw logo
            page.drawImage(headerLogoImage, {
                x: startX,
                y: logoY,
                width: headerLogoDims.width,
                height: headerLogoDims.height,
            });

            // Draw name next to logo (bold)
            page.drawText(name.trim(), {
                x: startX + headerLogoDims.width + HEADER.SPACING,
                y: headerY - HEADER.FONT_SIZE / 2,
                size: HEADER.FONT_SIZE,
                color: rgb(0, 0, 0),
                font: helveticaBoldFont,
            });
        } else {
            // No logo, just center the name (bold)
            const nameTextWidth = name.trim().length * (HEADER.FONT_SIZE * 0.6);
            page.drawText(name.trim(), {
                x: (pageWidth - nameTextWidth) / 2,
                y: headerY - HEADER.FONT_SIZE / 2,
                size: HEADER.FONT_SIZE,
                color: rgb(0, 0, 0),
                font: helveticaBoldFont,
            });
        }
    });
}

/**
 * Add footer with name to PDF pages
 * @param {PDFDocument} pdfDoc - The PDF document
 * @param {string} name - Name to display in footer
 */
function addFooter(pdfDoc, name) {
    if (!name || !name.trim()) return;

    const pages = pdfDoc.getPages();

    pages.forEach((page) => {
        const {
            width: pageWidth
        } = page.getSize();
        const footerTextWidth = name.trim().length * (FOOTER.FONT_SIZE * 0.6);
        const footerRightMargin = 20; // Margin from right edge

        page.drawText(name.trim(), {
            x: pageWidth - footerTextWidth - footerRightMargin,
            y: FOOTER.Y_OFFSET - FOOTER.FONT_SIZE / 2,
            size: FOOTER.FONT_SIZE,
            color: rgb(0, 0, 0),
        });
    });
}

/**
 * Add logo to PDF pages at specified position
 * @param {PDFDocument} pdfDoc - The PDF document
 * @param {Buffer} logoBytes - Logo image bytes
 * @param {string} position - Logo position (top-left, top-right, etc.)
 */
async function addLogo(pdfDoc, logoBytes, position) {
    let logoImage;

    // Try to embed as PNG first, then JPEG
    try {
        logoImage = await pdfDoc.embedPng(logoBytes);
    } catch (e) {
        logoImage = await pdfDoc.embedJpg(logoBytes);
    }

    const pages = pdfDoc.getPages();
    const logoDims = logoImage.scale(LOGO.SCALE);

    pages.forEach((page) => {
        const {
            width: pageWidth,
            height: pageHeight
        } = page.getSize();
        let x = 0;
        let y = 0;

        // Adjust position based on logoPosition
        if (position === 'top-left') {
            x = LOGO.MARGIN;
            y = pageHeight - logoDims.height - LOGO.MARGIN;
        } else if (position === 'top-right') {
            x = pageWidth - logoDims.width - LOGO.MARGIN;
            y = pageHeight - logoDims.height - LOGO.MARGIN;
        } else if (position === 'bottom-left') {
            x = LOGO.MARGIN;
            y = LOGO.MARGIN;
        } else if (position === 'bottom-right') {
            x = pageWidth - logoDims.width - LOGO.MARGIN;
            y = LOGO.MARGIN;
        }

        page.drawImage(logoImage, {
            x: x,
            y: y,
            width: logoDims.width,
            height: logoDims.height,
        });
    });
}

module.exports = {
    addWatermarkLogo,
    addWatermarkText,
    addHeader,
    addFooter,
    addLogo
};