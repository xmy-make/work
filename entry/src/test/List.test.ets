import localUnitTest from './LocalUnit.test';
import editorTest from './Editor.test';

export default function testsuite() {
  localUnitTest();
  editorTest();
}