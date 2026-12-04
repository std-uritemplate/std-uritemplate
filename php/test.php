#!/usr/bin/env php
<?php
use StdUriTemplate\StdUriTemplate;

require_once __DIR__.'/src/StdUriTemplate.php';

if ($argc != 3) {
    fwrite(STDERR, "Usage: " . $argv[0] . " <template_file> <data_file>\n");
    exit(1);
}

$template_file = $argv[1];
$data_file = $argv[2];

try {
    $json = file_get_contents($data_file);
    // objects stay stdClass: an array cannot tell {"0": "a"} from ["a"]
    $data = json_decode($json, false);
    // stdClass cannot hold a property name that starts with NUL
    $data = (array)($data ?? json_decode($json, true, 512, JSON_THROW_ON_ERROR));
} catch (FileNotFoundException $e) {
    fwrite(STDERR, "File '$data_file' not found.\n");
    exit(1);
} catch (JsonException $e) {
    fwrite(STDERR, "Error parsing JSON data: " . $e->getMessage() . "\n");
    exit(1);
}

try {
    $template = file_get_contents($template_file);
    $template = trim($template);
} catch (FileNotFoundException $e) {
    fwrite(STDERR, "File '$template_file' not found.\n");
    exit(1);
}

try {
    $result = StdUriTemplate::expand($template, $data);
    echo $result;
} catch (Exception $e) {
    fwrite(STDERR, "Error expanding template: " . $e->getMessage() . "\n");
    echo "false\n";
}

?>
