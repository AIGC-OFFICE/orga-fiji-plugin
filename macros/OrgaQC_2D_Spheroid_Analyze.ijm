// =============================================================================
// OrgaQC 2D Brightfield Spheroid / Organoid Quantification Macro (Single FOV / Stack)
// License: MIT (https://opensource.org/licenses/MIT)
// Repository: orga-fiji-plugin (Standalone Open-Source Local Synergy Tool)
//
// Scope:
//   - Zero-dependency native ImageJ / Fiji macro (no external format plugins).
//   - Designed for clear single-plane 2D brightfield images (TIFF, PNG, JPG) or
//     multi-slice TIFF Z-stacks (auto-selects sharpest focal plane or Min-Intensity).
//   - Outputs per-object CSV (area, equivalent diameter, spherical volume estimate,
//     circularity, solidity, Feret diameter, optical density proxy) + QC PNG overlay.
//
// Research Use Only (RUO):
//   These measurements reflect objective physical morphological parameters only and
//   are strictly for Research Use Only (RUO), not for medical or patient care decisions.
// =============================================================================

var RUO_NOTICE = "Research Use Only (RUO): Objective physical morphology parameters only; not intended for medical or patient care decisions.";

macro "OrgaQC 2D Spheroid Analyze" {
    // 1. Acquire input image (active window or file picker)
    openedByMacro = false;
    inputPath = "";
    if (nImages == 0) {
        inputPath = File.openDialog("Select a 2D Brightfield TIFF/PNG/JPG or Z-stack TIFF");
        if (inputPath == "") {
            exit("Cancelled: no image selected.");
        }
        open(inputPath);
        openedByMacro = true;
    }

    origId = getImageID();
    origTitle = getTitle();
    if (inputPath == "") {
        dirInfo = getDirectory("image");
        if (dirInfo != "") {
            inputPath = dirInfo + origTitle;
        }
    }

    // 2. Detect existing physical calibration
    getPixelSize(unit, pw, ph);
    detectedUmPerPx = 1.0;
    hasEmbeddedScale = false;
    unitLower = toLowerCase(unit);
    microSign = fromCharCode(181) + "m";
    greekMu = fromCharCode(956) + "m";
    if (pw > 0 && (unitLower == "um" || unitLower == "micron" || unitLower == "microns" || unitLower == microSign || unitLower == greekMu)) {
        detectedUmPerPx = pw;
        hasEmbeddedScale = true;
    } else if (pw > 0 && unitLower == "mm") {
        detectedUmPerPx = pw * 1000.0;
        hasEmbeddedScale = true;
    } else if (pw > 0 && unitLower == "nm") {
        detectedUmPerPx = pw / 1000.0;
        hasEmbeddedScale = true;
    }

    getDimensions(imgW, imgH, imgC, imgZ, imgT);
    totalSlices = maxOf(imgZ, imgT);

    // 3. Interactive parameter dialog (compatible with ImageJ 1.x & Fiji)
    Dialog.create("OrgaQC 2D Spheroid / Organoid Quantification (MIT)");
    Dialog.addMessage("Local 2D brightfield spheroid & organoid counting (zero cloud cost).");
    if (hasEmbeddedScale) {
        Dialog.addMessage("Embedded pixel scale detected: " + d2s(detectedUmPerPx, 4) + " um/px");
    } else {
        Dialog.addMessage("No um/px scale embedded. Enter your objective calibration below:");
    }
    Dialog.addNumber("Pixel size (um/px):", detectedUmPerPx, 4, 8, "um/px");
    Dialog.addChoice("Z-stack handling (if >1 slice):", newArray("Auto Best-Focus Slice", "Min Intensity Projection", "Current Slice Only"), "Auto Best-Focus Slice");
    Dialog.addChoice("Auto-threshold method:", newArray("Otsu", "Triangle", "Default", "Huang", "Yen", "MinError"), "Otsu");
    Dialog.addNumber("Background rolling ball (px):", 60, 0, 6, "px");
    Dialog.addNumber("Gaussian blur sigma (px):", 1.5, 2, 6, "px");
    Dialog.addNumber("Min object area (um^2):", 500, 1, 8, "um^2");
    Dialog.addNumber("Max object area (um^2):", 2000000, 1, 10, "um^2");
    Dialog.addNumber("Min circularity (0-1):", 0.25, 2, 6, "");
    Dialog.addCheckbox("Apply watershed split for touching spheroids", true);
    Dialog.addCheckbox("Exclude objects touching image border", true);
    Dialog.addCheckbox("Save CSV + QC overlay PNG to disk", true);
    Dialog.addMessage("Note: For multi-layer 3D Matrigel Z-stacks, 96/384-well plates, or 4PL IC50,\nuse OrgaQC Vision AI (https://vision.orgaqc.com).");
    Dialog.show();

    umPerPx = Dialog.getNumber();
    zMode = Dialog.getChoice();
    thresholdMethod = Dialog.getChoice();
    rollingBall = Dialog.getNumber();
    blurSigma = Dialog.getNumber();
    minAreaUm2 = Dialog.getNumber();
    maxAreaUm2 = Dialog.getNumber();
    minCirc = Dialog.getNumber();
    useWatershed = Dialog.getCheckbox();
    excludeEdges = Dialog.getCheckbox();
    saveOutputs = Dialog.getCheckbox();

    if (umPerPx <= 0) {
        exit("Invalid parameter: pixel size (um/px) must be > 0.");
    }

    outDir = "";
    if (saveOutputs) {
        if (inputPath != "") {
            defaultDir = File.getParent(inputPath);
            outDir = defaultDir + File.separator + "orgaqc_2d_output";
            if (!File.exists(outDir)) {
                File.makeDirectory(outDir);
            }
        } else {
            outDir = getDirectory("Choose Output Directory for CSV & QC Overlay");
            if (outDir == "") {
                saveOutputs = false;
            }
        }
    }

    setBatchMode(true);

    // 4. Resolve single working 2D brightfield plane
    selectImage(origId);
    selectedSliceLabel = "single_plane";
    bestFocusScore = 0.0;
    workId = 0;

    if (totalSlices > 1) {
        if (zMode == "Auto Best-Focus Slice") {
            bestIdx = 1;
            bestScore = -1.0;
            for (s = 1; s <= totalSlices; s++) {
                selectImage(origId);
                setSlice(s);
                score = computeSliceFocusScore(origId);
                if (score > bestScore) {
                    bestScore = score;
                    bestIdx = s;
                }
            }
            selectImage(origId);
            setSlice(bestIdx);
            run("Duplicate...", "title=orga_work_raw");
            workId = getImageID();
            selectedSliceLabel = "slice_" + IJ.pad(bestIdx, 3);
            bestFocusScore = bestScore;
        } else if (zMode == "Min Intensity Projection") {
            selectImage(origId);
            run("Z Project...", "projection=[Min Intensity]");
            rename("orga_work_raw");
            workId = getImageID();
            selectedSliceLabel = "min_intensity_proj";
            bestFocusScore = computeSliceFocusScore(workId);
        } else {
            curIdx = getSliceNumber();
            run("Duplicate...", "title=orga_work_raw");
            workId = getImageID();
            selectedSliceLabel = "slice_" + IJ.pad(curIdx, 3);
            bestFocusScore = computeSliceFocusScore(workId);
        }
    } else {
        selectImage(origId);
        run("Duplicate...", "title=orga_work_raw");
        workId = getImageID();
        bestFocusScore = computeSliceFocusScore(workId);
    }

    // Ensure 8-bit grayscale for consistent rolling-ball & optical density calculation
    selectImage(workId);
    if (bitDepth() == 24) {
        run("8-bit");
    } else if (bitDepth() == 16 || bitDepth() == 32) {
        run("Enhance Contrast", "saturated=0.1");
        run("8-bit");
    }
    run("Set Scale...", "distance=1 known=" + umPerPx + " unit=um");

    // Estimate brightfield background reference intensity (upper 90th percentile proxy)
    bgIntensity = estimateBackgroundIntensity(workId);

    // 5. Brightfield 2D segmentation mask
    selectImage(workId);
    run("Duplicate...", "title=orga_mask");
    maskId = getImageID();
    selectImage(maskId);
    if (rollingBall > 0) {
        run("Subtract Background...", "rolling=" + rollingBall + " light");
    }
    if (blurSigma > 0) {
        run("Gaussian Blur...", "sigma=" + blurSigma);
    }
    setOption("BlackBackground", true);
    setAutoThreshold(thresholdMethod);
    run("Convert to Mask");
    run("Fill Holes");
    run("Open");
    if (useWatershed) {
        run("Watershed");
    }

    // 6. Measure particles redirected to unmodified raw 2D plane
    run("Clear Results");
    roiManager("reset");
    run("Set Measurements...", "area mean standard min centroid perimeter bounding fit shape feret's integrated redirect=orga_work_raw decimal=4");

    paFlags = "size=" + minAreaUm2 + "-" + maxAreaUm2 + " circularity=" + minCirc + "-1.00 show=Nothing display clear add";
    if (excludeEdges) {
        paFlags = "size=" + minAreaUm2 + "-" + maxAreaUm2 + " circularity=" + minCirc + "-1.00 show=Nothing display exclude clear add";
    }
    selectImage(maskId);
    run("Analyze Particles...", paFlags);

    nObj = nResults;
    baseName = stripExtension(origTitle);

    // 7. Build CSV tables (objects + FOV summary)
    objCsv = "fov_id,selected_slice,object_id,area_um2,equivalent_diameter_um,estimated_volume_um3,major_axis_um,minor_axis_um,perimeter_um,feret_diameter_um,circularity,solidity,aspect_ratio,roundness,centroid_x_um,centroid_y_um,mean_intensity,mean_optical_density,um_per_pixel,ruo_notice\n";

    totalArea = 0.0;
    totalVol = 0.0;
    sumEqDiam = 0.0;
    sumCirc = 0.0;

    for (i = 0; i < nObj; i++) {
        areaUm2 = getResult("Area", i);
        eqDiamUm = 2.0 * sqrt(areaUm2 / PI);
        estVolUm3 = (PI / 6.0) * pow(eqDiamUm, 3);
        majorUm = getResult("Major", i);
        minorUm = getResult("Minor", i);
        perimUm = getResult("Perim.", i);
        feretUm = getResult("Feret", i);
        circ = getResult("Circ.", i);
        solidity = getResult("Solidity", i);
        ar = getResult("AR", i);
        roundVal = getResult("Round", i);
        cxUm = getResult("X", i);
        cyUm = getResult("Y", i);
        meanInt = getResult("Mean", i);
        safeInt = maxOf(meanInt, 1.0);
        meanOd = maxOf(0.0, -log(safeInt / bgIntensity) / log(10.0));

        totalArea += areaUm2;
        totalVol += estVolUm3;
        sumEqDiam += eqDiamUm;
        sumCirc += circ;

        objCsv = objCsv + csvEscape(baseName) + "," +
                  csvEscape(selectedSliceLabel) + "," +
                  (i + 1) + "," +
                  d2s(areaUm2, 2) + "," +
                  d2s(eqDiamUm, 2) + "," +
                  d2s(estVolUm3, 1) + "," +
                  d2s(majorUm, 2) + "," +
                  d2s(minorUm, 2) + "," +
                  d2s(perimUm, 2) + "," +
                  d2s(feretUm, 2) + "," +
                  d2s(circ, 4) + "," +
                  d2s(solidity, 4) + "," +
                  d2s(ar, 4) + "," +
                  d2s(roundVal, 4) + "," +
                  d2s(cxUm, 2) + "," +
                  d2s(cyUm, 2) + "," +
                  d2s(meanInt, 2) + "," +
                  d2s(meanOd, 4) + "," +
                  d2s(umPerPx, 4) + "," +
                  csvEscape(RUO_NOTICE) + "\n";
    }

    meanArea = 0.0;
    meanEqDiam = 0.0;
    meanCirc = 0.0;
    if (nObj > 0) {
        meanArea = totalArea / nObj;
        meanEqDiam = sumEqDiam / nObj;
        meanCirc = sumCirc / nObj;
    }

    sourceType = "single_2d";
    if (totalSlices > 1) {
        sourceType = "tiff_zstack";
    }

    summaryCsv = "fov_id,source_type,slice_count,selected_slice,focus_score,object_count,total_area_um2,mean_area_um2,mean_equivalent_diameter_um,total_estimated_volume_um3,mean_circularity,um_per_pixel,threshold_method,ruo_notice\n";
    summaryCsv = summaryCsv + csvEscape(baseName) + "," +
                  sourceType + "," +
                  totalSlices + "," +
                  csvEscape(selectedSliceLabel) + "," +
                  d2s(bestFocusScore, 3) + "," +
                  nObj + "," +
                  d2s(totalArea, 2) + "," +
                  d2s(meanArea, 2) + "," +
                  d2s(meanEqDiam, 2) + "," +
                  d2s(totalVol, 1) + "," +
                  d2s(meanCirc, 4) + "," +
                  d2s(umPerPx, 4) + "," +
                  thresholdMethod + "," +
                  csvEscape(RUO_NOTICE) + "\n";

    // 8. Render QC visual overlay (#FF6B35 scientific contour color)
    selectImage(workId);
    run("Duplicate...", "title=" + baseName + "_qc_overlay");
    qcId = getImageID();
    selectImage(qcId);
    run("RGB Color");
    setForegroundColor(255, 107, 53);
    setLineWidth(2);
    setFont("SansSerif", 12, "bold");
    roiCount = roiManager("count");
    for (i = 0; i < roiCount; i++) {
        roiManager("select", i);
        run("Draw", "slice");
        if (i < nObj) {
            cxPx = round(getResult("X", i) / umPerPx);
            cyPx = round(getResult("Y", i) / umPerPx);
            drawString("" + (i + 1), cxPx - 4, cyPx + 4);
        }
    }
    run("Select None");

    // 9. Save artifacts if requested
    if (saveOutputs && outDir != "") {
        objCsvPath = outDir + File.separator + baseName + "_objects.csv";
        sumCsvPath = outDir + File.separator + baseName + "_summary.csv";
        qcPngPath = outDir + File.separator + baseName + "_qc_overlay.png";
        File.saveString(objCsv, objCsvPath);
        File.saveString(summaryCsv, sumCsvPath);
        selectImage(qcId);
        saveAs("PNG", qcPngPath);
    }

    // Cleanup scratch windows
    selectImage(maskId);
    close();
    selectImage(workId);
    close();

    setBatchMode(false);
    selectImage(qcId);

    print("============================================================");
    print("[OrgaQC 2D Fiji Plugin] Completed: " + origTitle);
    print("  Slices: " + totalSlices + " | Selected: " + selectedSliceLabel + " | Focus Score: " + d2s(bestFocusScore, 2));
    print("  Detected Objects: " + nObj + " | Total Area: " + d2s(totalArea, 1) + " um^2 | Mean Eq. Diameter: " + d2s(meanEqDiam, 1) + " um");
    if (saveOutputs && outDir != "") {
        print("  Saved CSV & QC Overlay to: " + outDir);
    }
    if (totalSlices > 1) {
        print("  Tip: Multi-slice Z-stack detected. For 3D Matrigel EDoF fusion, 96/384-well plates,");
        print("       time-lapse tracking, or 4PL IC50 fitting, try OrgaQC Vision AI: https://vision.orgaqc.com");
    }
    print("  " + RUO_NOTICE);
    print("============================================================");
}

function computeSliceFocusScore(imgId) {
    selectImage(imgId);
    run("Duplicate...", "title=__orga_focus_tmp");
    tmpId = getImageID();
    selectImage(tmpId);
    if (bitDepth() == 24) {
        run("8-bit");
    }
    run("Find Edges");
    getRawStatistics(nPix, meanVal, minVal, maxVal, stdVal);
    close();
    return stdVal;
}

function estimateBackgroundIntensity(imgId) {
    selectImage(imgId);
    getHistogram(values, counts, 256);
    total = 0;
    for (k = 0; k < 256; k++) {
        total += counts[k];
    }
    target = total * 0.90;
    acc = 0;
    p90 = 220.0;
    for (k = 0; k < 256; k++) {
        acc += counts[k];
        if (acc >= target) {
            p90 = maxOf(values[k], 1.0);
            break;
        }
    }
    return p90;
}

function stripExtension(name) {
    dot = lastIndexOf(name, ".");
    if (dot > 0) {
        return substring(name, 0, dot);
    }
    return name;
}

function csvEscape(str) {
    cleaned = replace(str, "\"", "\"\"");
    return "\"" + cleaned + "\"";
}
