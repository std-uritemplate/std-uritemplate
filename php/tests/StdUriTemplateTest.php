<?php

use PHPUnit\Framework\TestCase;
use StdUriTemplate\StdUriTemplate;

final class StdUriTemplateTest extends TestCase
{
    public function testRfc6570Example(): void
    {
        $this->assertSame('?x=1024&y=768', StdUriTemplate::expand('{?x,y}', ['x' => '1024', 'y' => '768']));
    }
}
