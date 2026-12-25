// Loads a QML ".pragma library" file into node: the functions named in `names`.
const fs = require("fs"), path = require("path");
module.exports = (file, names) => {
    const src = fs.readFileSync(path.join(__dirname, "..", "PearShell", file), "utf8").replace(/^\.pragma library$/m, "");
    return new Function(src + "\nreturn { " + names.join(", ") + " };")();
};
