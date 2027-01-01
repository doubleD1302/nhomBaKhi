package com.nhomxx.parttime;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;

import org.junit.Test;

public class AccountFormTest {
    @Test public void emailFollowsServerRule() {
        assertNull(AccountForm.email("an@example.test"));
        for (String bad : new String[]{"", "an", "an@example", "a n@example.test", "a@@b.c"}) assertNotNull(bad, AccountForm.email(bad));
    }

    @Test public void passwordIsCountedInBytes() {
        assertNotNull(AccountForm.password("1234567"));
        assertNull(AccountForm.password("12345678"));
        assertNull(AccountForm.password("a".repeat(72)));
        assertEquals("Mật khẩu quá dài", AccountForm.password("ậ".repeat(25)));
    }

    @Test public void phoneIsOptional() {
        assertNull(AccountForm.phone(""));
        assertNull(AccountForm.phone("+84900000000"));
        assertNotNull(AccountForm.phone("0900 000 000"));
    }

    @Test public void recoveryCodeHasEightDigits() {
        assertNull(AccountForm.code("01234567"));
        assertNotNull(AccountForm.code("1234567"));
    }

    @Test public void studentsCannotOpenAdmin() {
        assertEquals(true, Session.allows("QUAN_TRI"));
        assertEquals(true, Session.allows("NHA_TUYEN_DUNG"));
        assertEquals(false, Session.allows("SINH_VIEN"));
        assertEquals(false, Session.allows(""));
    }
}
