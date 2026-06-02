"use strict";
var __importDefault = (this && this.__importDefault) || function (mod) {
    return (mod && mod.__esModule) ? mod : { "default": mod };
};
Object.defineProperty(exports, "__esModule", { value: true });
exports.handler = void 0;
const aws_sdk_1 = __importDefault(require("aws-sdk"));
const unzipper_1 = __importDefault(require("unzipper"));
const child_process_1 = __importDefault(require("child_process"));
const util_1 = __importDefault(require("util"));
const promises_1 = __importDefault(require("fs/promises"));
const fs_1 = require("fs");
const S3 = new aws_sdk_1.default.S3();
const exec = util_1.default.promisify(child_process_1.default.exec);
const performShapefileTransform = async (input, output) => {
    console.time('Shapefile transform');
    const dest_dir = await promises_1.default.mkdtemp('/tmp/');
    await new Promise(resolve => {
        S3.getObject({
            Bucket: input.bucketName,
            Key: input.key,
        })
            .createReadStream()
            .pipe(unzipper_1.default.Extract({ path: dest_dir }))
            .on('close', resolve);
    });
    const shapefile_path = dest_dir + '/' + (await promises_1.default.readdir(dest_dir)).find(filename => filename.toLowerCase().endsWith('.shp'));
    const geojson_output_path = dest_dir + '/' + `${input.geojsonId}.geojson`;
    const ogr2ogrcmd = ['ogr2ogr', '-f', 'GeoJSON', geojson_output_path, shapefile_path].join(' ');
    await exec(ogr2ogrcmd);
    // Wait for the write stream (upload to S3) to finish
    await S3.upload({
        Bucket: output.bucketName,
        Key: output.key,
        Body: fs_1.createReadStream(geojson_output_path),
    }).promise();
    console.timeEnd('Shapefile transform');
};
const handler = async (event) => {
    console.log("Received event:", event);
    const output = {
        bucketName: process.env.INTERIM_BUCKET,
        key: `geojson-process/${event.geojsonId}.geojson`,
    };
    console.log("Uploading results to:", output);
    await performShapefileTransform(event, output);
    return output;
};
exports.handler = handler;
//# sourceMappingURL=index.js.map